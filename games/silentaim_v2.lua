local ENV = (getgenv and getgenv()) or _G
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()
local T, S, K = EXORA.T, EXORA.S, EXORA.K

-- ---------------------------------------------------------------- menu rows

local PAGES = {
    { name = "Aim", id = "Aim", icon = "crosshair", tabs = {
        { name = "Silent Aim", id = "SA", left = {
            T("Silent Aim Enabled", false),
            T("Team Check",         true),
            T("Scatter (200 pts)",  true),
            T("Proximity to Mouse", true),
            T("Cluster Pellets",    false),
        }, right = {
            S("FOV",        250,  50, 600, " px"),
            S("Prediction", 140,   0, 500, ""),
            K("Toggle Key", "RightAlt"),
        }},
        { name = "Damage", id = "DMG", left = {
            T("One Shot",      false),
            T("Rapid Fire",    false),
            T("Force Head",    false),
            T("Extend Range",  false),
        }, right = {
            S("Pellet Mult",   10,  1,  50, "x"),
            S("Extra Shots",    1,  1,  10, "x"),
            S("Range",        500, 50, 2000, " st"),
        }},
        { name = "AimViewer", id = "AV", left = {
            T("AimViewer Enabled", true),
            K("AimViewer Key", "RightControl"),
        }, right = {} },
    }},
}

-- ---------------------------------------------------------------- game logic

local function features(ctx)
    local Values, track = ctx.Values, ctx.track

    local Players          = game:GetService("Players")
    local RunService       = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local lp               = Players.LocalPlayer

    local P = "Aim/SA/"
    local function enabled()    return Values[P .. "Silent Aim Enabled"] end
    local function teamcheck()  return Values[P .. "Team Check"] end
    local function scatter()    return Values[P .. "Scatter (200 pts)"] end
    local function proximity()  return Values[P .. "Proximity to Mouse"] end
    local function cluster()    return Values[P .. "Cluster Pellets"] end
    local D = "Aim/DMG/"
    local function oneshot()     return Values[D .. "One Shot"] end
    local function pelletMult()  return Values[D .. "Pellet Mult"] or 10 end
    local function rapidfire()   return Values[D .. "Rapid Fire"] end
    local function extraShots()  return Values[D .. "Extra Shots"] or 1 end
    local function forcehead()    return Values[D .. "Force Head"] end
    local function extrange()     return Values[D .. "Extend Range"] end
    local function rangeVal()     return Values[D .. "Range"] or 500 end
    local function fov()        return Values[P .. "FOV"] or 250 end
    local function prediction() return (Values[P .. "Prediction"] or 140) / 1000 end

    -- ── scatter: 200-point body sampling ──────────────────────────────

    local SAMPLE_PARTS = {
        "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart",
        "LeftUpperArm",  "LeftLowerArm",  "LeftHand",
        "RightUpperArm", "RightLowerArm", "RightHand",
        "LeftUpperLeg",  "LeftLowerLeg",  "LeftFoot",
        "RightUpperLeg", "RightLowerLeg", "RightFoot",
        "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
    }
    local FRAC_OFFSETS = {
        Vector3.new(0,0,0),    Vector3.new(0,.42,0),   Vector3.new(0,-.42,0),
        Vector3.new(.38,0,0),  Vector3.new(-.38,0,0),  Vector3.new(0,0,.38),
        Vector3.new(0,0,-.38), Vector3.new(.28,.28,0),  Vector3.new(-.28,.28,0),
        Vector3.new(.28,-.28,0), Vector3.new(-.28,-.28,0),
        Vector3.new(0,.20,.28), Vector3.new(0,-.20,.28),
    }

    local ptCache, ptCacheChar = {}, nil
    local function getPoints(char)
        if char == ptCacheChar then return ptCache end
        ptCacheChar = char; ptCache = {}
        for _, name in ipairs(SAMPLE_PARTS) do
            local part = char:FindFirstChild(name)
            if part then
                local sz = part.Size
                for _, f in ipairs(FRAC_OFFSETS) do
                    table.insert(ptCache, { part = part, offset = Vector3.new(sz.X*f.X, sz.Y*f.Y, sz.Z*f.Z) })
                end
            end
        end
        return ptCache
    end

    local function getClosestPoint(char, screenPos)
        local cam  = workspace.CurrentCamera
        local root = char:FindFirstChild("HumanoidRootPart")
        local vel  = root and root.AssemblyLinearVelocity or Vector3.zero
        local pred = prediction()
        local pts  = getPoints(char)
        local bestD, bestPos, bestPart = math.huge, nil, nil
        for _, pt in ipairs(pts) do
            local wpos = (pt.part.CFrame * CFrame.new(pt.offset)).Position + vel * pred
            local sc, on = cam:WorldToViewportPoint(wpos)
            if on then
                local d = (Vector2.new(sc.X, sc.Y) - screenPos).Magnitude
                if d < bestD then bestD = d; bestPos = wpos; bestPart = pt.part end
            end
        end
        return bestPos, bestPart
    end

    -- ── targeting state ────────────────────────────────────────────────

    local target_pos  = Vector3.zero
    local target_part = nil
    local target_char = nil
    local targeting   = false

    local function isAlive(char)
        local h = char and char:FindFirstChildOfClass("Humanoid")
        return h and h.Health > 0
    end

    -- FOV check against mouse position
    local function getTarget()
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        local best, bd = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            if teamcheck() and lp.Team ~= nil and lp.Team == p.Team then continue end
            local char = p.Character
            if not isAlive(char) then continue end
            local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
            if not part then continue end
            local sc, on = cam:WorldToViewportPoint(part.Position)
            if not on then continue end
            local d = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
            if d < fov() and d < bd then best = p; bd = d end
        end
        return best
    end

    -- ── FOV circle (follows mouse) ─────────────────────────────────────

    local circle
    pcall(function()
        circle           = Drawing.new("Circle")
        circle.Visible   = false
        circle.Thickness = 1.5
        circle.NumSides  = 64
        circle.Color     = Color3.fromRGB(120, 120, 120)
        circle.Filled    = false
    end)

    track(RunService.RenderStepped:Connect(function()
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        if circle then
            circle.Position = mousePos
            circle.Radius   = fov()
            circle.Visible  = enabled() and true or false
        end
        if not enabled() then
            targeting = false; target_char = nil
            if circle then circle.Color = Color3.fromRGB(120, 120, 120) end
            return
        end
        local t = getTarget()
        if t and t.Character then
            local char = t.Character
            target_char = char
            if scatter() then
                local sp = proximity() and mousePos or Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
                local pos, part = getClosestPoint(char, sp)
                if pos then
                    target_pos = pos; target_part = part; targeting = true
                    if circle then circle.Color = Color3.fromRGB(255, 80, 80) end
                    return
                end
            else
                local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
                local root = char:FindFirstChild("HumanoidRootPart")
                if part then
                    local vel = root and root.AssemblyLinearVelocity or Vector3.zero
                    target_pos = part.Position + vel * prediction()
                    target_part = part; targeting = true
                    if circle then circle.Color = Color3.fromRGB(255, 80, 80) end
                    return
                end
            end
        end
        targeting = false; target_char = nil
        if circle then circle.Color = Color3.fromRGB(120, 120, 120) end
    end))

    -- ── beam redirect (cluster mode only) ─────────────────────────────

    track(workspace.DescendantAdded:Connect(function(obj)
        if not (obj:IsA("Beam") and obj.Parent and obj.Parent.Name == "BULLET_RAYS") then return end
        if not (enabled() and targeting and cluster()) then return end
        local att0 = obj.Attachment0; local att1 = obj.Attachment1
        if not (att0 and att1 and att0.Parent and att1.Parent) then return end
        local myChar = lp.Character
        if myChar then
            local myRoot = myChar:FindFirstChild("HumanoidRootPart")
            if myRoot then
                local muzzleWP = att0.Parent.CFrame:PointToWorldSpace(att0.Position)
                if (muzzleWP - myRoot.Position).Magnitude > 20 then return end
            end
        end
        local par      = att1.Parent
        local localPos = par.CFrame:PointToObjectSpace(target_pos)
        att1.Position  = localPos
        local hbConn
        hbConn = RunService.Heartbeat:Connect(function()
            if not (obj.Parent and att1.Parent) then hbConn:Disconnect(); return end
            att1.Position = localPos
        end)
        task.delay(0.5, function() if hbConn then hbConn:Disconnect() end end)
    end))

    -- ── mouse remote + gun hook ────────────────────────────────────────

    local mouse_remote = nil
    local mouse_arg    = nil
    local gun_conn     = nil

    local function connectGun(tool)
        if gun_conn then gun_conn:Disconnect(); gun_conn = nil end
        gun_conn = tool.Activated:Connect(function()
            if enabled() and targeting and mouse_remote then
                mouse_remote:FireServer(mouse_arg, target_pos)
            end
        end)
    end
    local function hookChar(char)
        local tool = char:FindFirstChildWhichIsA("Tool")
        if tool then connectGun(tool) end
        char.ChildAdded:Connect(function(o)
            if o:IsA("Tool") then connectGun(o) end
        end)
        char.ChildRemoved:Connect(function(o)
            if o:IsA("Tool") and gun_conn then gun_conn:Disconnect(); gun_conn = nil end
        end)
    end
    local c0 = lp.Character; if c0 then hookChar(c0) end
    track(lp.CharacterAdded:Connect(hookChar))

    -- ── extend range: patch Range NumberValue in current tool ──────────

    track(RunService.Heartbeat:Connect(function()
        if not extrange() then return end
        local char = lp.Character
        if not char then return end
        for _, obj in ipairs(char:GetChildren()) do
            if obj:IsA("Tool") then
                for _, v in ipairs(obj:GetDescendants()) do
                    if v:IsA("NumberValue") and v.Name:lower() == "range" then
                        v.Value = rangeVal()
                    end
                end
            end
        end
    end))

    -- ── __namecall hook ────────────────────────────────────────────────

    local mt      = getrawmetatable(game)
    local old_nc  = mt.__namecall
    local old_idx = mt.__index
    setreadonly(mt, false)
    mt.__index    = newcclosure(function(self, key) return old_idx(self, key) end)
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if method == "FireServer" and not checkcaller() then
            local args = table.pack(...)
            if typeof(args[1]) == "string" and typeof(args[2]) == "Vector3" and not mouse_remote then
                mouse_remote = self; mouse_arg = args[1]
                warn("[SA] MousePos remote:", self.Name, "/", args[1])
            end
            if args[1] == "ShootGun" and type(args[4]) == "table" then
                local origin = workspace.CurrentCamera.CFrame.Position

                -- build a synthetic pellet aimed at a target part
                local function makePellet(part)
                    local pos = part.Position
                    local dir = (origin - pos).Unit
                    return { Result1 = pos, AimPosition = pos, Result2 = part, Result3 = dir }
                end

                -- extend range: if no valid hits (all out of range), inject pellets at target
                if extrange() and targeting and target_part then
                    local hasHit = false
                    for _, b in ipairs(args[4]) do
                        if type(b) == "table" and b.Result2 and typeof(b.Result2) == "Instance" then
                            hasHit = true; break
                        end
                    end
                    if not hasHit then
                        local headPart = target_part.Parent and target_part.Parent:FindFirstChild("Head") or target_part
                        args[4] = {}
                        for i = 1, 5 do table.insert(args[4], makePellet(headPart)) end
                    end
                end

                -- force head: replace all hit parts with Head
                if forcehead() then
                    for _, b in ipairs(args[4]) do
                        if type(b) == "table" and b.Result2 and typeof(b.Result2) == "Instance" then
                            local head = b.Result2.Parent and b.Result2.Parent:FindFirstChild("Head")
                            if head then
                                b.Result2 = head; b.Result1 = head.Position
                                if b.AimPosition ~= nil then b.AimPosition = head.Position end
                            end
                        end
                    end
                end

                -- one shot: inject many head pellets directly (guarantees kill)
                if oneshot() then
                    local hitPart = nil
                    for _, b in ipairs(args[4]) do
                        if type(b) == "table" and b.Result2 and typeof(b.Result2) == "Instance" then
                            hitPart = b.Result2.Parent and b.Result2.Parent:FindFirstChild("Head") or b.Result2
                            break
                        end
                    end
                    if not hitPart and targeting and target_part then
                        hitPart = target_part.Parent and target_part.Parent:FindFirstChild("Head") or target_part
                    end
                    if hitPart then
                        local mult = {}
                        local n = pelletMult()
                        for i = 1, n do table.insert(mult, makePellet(hitPart)) end
                        args[4] = mult
                    end
                end

                -- rapid fire: fire extra shots in same tick
                if rapidfire() then
                    local extra = extraShots()
                    for i = 1, extra do
                        old_nc(self, table.unpack(args, 1, args.n))
                    end
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end

            if enabled() and targeting then
                local origin = workspace.CurrentCamera.CFrame.Position
                local dir    = (target_pos - origin).Unit

                if args[1] == "ShootGun" and type(args[4]) == "table" then
                    if cluster() then
                        for _, b in ipairs(args[4]) do
                            if type(b) == "table" then
                                b.Result1 = target_pos; b.Result2 = target_part; b.Result3 = -dir
                                if b.AimPosition ~= nil then b.AimPosition = target_pos end
                            end
                        end
                    else
                        for _, b in ipairs(args[4]) do
                            if type(b) == "table" then
                                b.Result1 = target_pos; b.Result2 = target_part; b.Result3 = -dir
                                if b.AimPosition ~= nil then b.AimPosition = target_pos end
                                break
                            end
                        end
                    end
                    return old_nc(self, table.unpack(args, 1, args.n))
                end

                if args[1] == "ShootGun" and typeof(args[5]) == "Vector3" then
                    args[5] = target_pos; args[6] = target_part; args[7] = -dir
                    return old_nc(self, table.unpack(args, 1, args.n))
                end

                if args[1] == "backdoor" and typeof(args[5]) == "Vector3" then
                    args[5] = target_pos; args[6] = target_part; args[7] = -dir
                    return old_nc(self, table.unpack(args, 1, args.n))
                end
            end
        end
        return old_nc(self, ...)
    end)
    setreadonly(mt, true)

    track({ Disconnect = function()
        setreadonly(mt, false); mt.__namecall = old_nc; mt.__index = old_idx; setreadonly(mt, true)
        if circle then pcall(function() circle:Remove() end) end
    end })

    -- ── toggle keybind ─────────────────────────────────────────────────

    local kCache = {}
    local function keyOf(n)
        if kCache[n] == nil then
            local ok, v = pcall(function() return Enum.KeyCode[n] end)
            kCache[n] = ok and v or false
        end
        return kCache[n]
    end

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        local kName = Values[P .. "Toggle Key"] or "RightAlt"
        local kCode = keyOf(kName)
        if kCode and inp.KeyCode == kCode then
            Values[P .. "Silent Aim Enabled"] = not Values[P .. "Silent Aim Enabled"]
        end
    end))

    -- ================================================================
    -- AimViewer
    -- ================================================================

    local AV = "Aim/AV/"
    local function avEnabled() return Values[AV .. "AimViewer Enabled"] end

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local mouse2            = lp:GetMouse()

    local MainModule
    pcall(function()
        MainModule = require(ReplicatedStorage:WaitForChild("MainModule", 3))
    end)

    local function getHandle(character)
        if MainModule then
            local ok, gun = pcall(function() return MainModule.GunHold(character) end)
            if ok and gun and gun[1] then
                local h = gun[1]:FindFirstChild("Handle")
                if h and h:IsA("BasePart") then return h end
            end
        end
        for _, obj in ipairs(character:GetChildren()) do
            if obj:IsA("Tool") then
                local h = obj:FindFirstChild("Handle")
                if h and h:IsA("BasePart") then return h end
            end
        end
        return character:FindFirstChild("HumanoidRootPart")
    end

    local function getAimPos(character, isSelf)
        local be = character:FindFirstChild("BodyEffects")
        if be then
            local mp = be:FindFirstChild("MousePos")
            if mp then return mp.Value end
        end
        if isSelf then return mouse2.Hit.Position end
        return nil
    end

    local Ignored = workspace:FindFirstChild("Ignored")
    if not Ignored then
        Ignored = Instance.new("Folder")
        Ignored.Name = "Ignored"
        Ignored.Parent = workspace
    end

    local function makeTracer(from, to, color)
        local dir = to - from
        if dir.Magnitude < 1 then return nil end
        local len = math.clamp(dir.Magnitude, 5, 500)
        local p = Instance.new("Part")
        p.Name         = "AVTracer"
        p.Anchored     = true
        p.CanCollide   = false
        p.CanQuery     = false
        p.CanTouch     = false
        p.Shape        = Enum.PartType.Cylinder
        p.Size         = Vector3.new(len, 0.08, 0.08)
        p.Transparency = 0.2
        p.Material     = Enum.Material.Neon
        p.BrickColor   = BrickColor.new(color)
        p.CFrame       = CFrame.new(from, from + dir.Unit) * CFrame.new(0, 0, -len * 0.5) * CFrame.Angles(0, math.pi / 2, 0)
        p.Parent       = Ignored
        return p
    end

    local function findPlayerByName(name)
        local low = name:lower()
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Name:lower() == low or p.DisplayName:lower() == low then return p end
        end
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Name:lower():find(low, 1, true) or p.DisplayName:lower():find(low, 1, true) then return p end
        end
        return nil
    end

    -- floating input panel
    local avGui
    pcall(function()
        avGui = Instance.new("ScreenGui")
        avGui.Name           = "AimViewerGui"
        avGui.ResetOnSpawn   = false
        avGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        avGui.Parent         = typeof(gethui) == "function" and gethui() or game:GetService("CoreGui")
    end)
    if not avGui or not avGui.Parent then
        avGui = Instance.new("ScreenGui")
        avGui.Name           = "AimViewerGui"
        avGui.ResetOnSpawn   = false
        avGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        avGui.Parent         = lp:WaitForChild("PlayerGui")
    end

    local function mkFrame(props, parent)
        local f = Instance.new("Frame")
        for k,v in pairs(props) do f[k] = v end
        f.Parent = parent; return f
    end
    local function mkLabel(props, parent)
        local l = Instance.new("TextLabel")
        for k,v in pairs(props) do l[k] = v end
        l.Parent = parent; return l
    end
    local function mkButton(props, parent)
        local b = Instance.new("TextButton")
        for k,v in pairs(props) do b[k] = v end
        b.Parent = parent; return b
    end
    local function mkCorner(r, parent)
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = parent
    end
    local function mkStroke(col, t, parent)
        local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = t; s.Parent = parent
    end

    local panel = mkFrame({
        Size = UDim2.new(0, 260, 0, 100),
        Position = UDim2.new(0, 40, 0, 220),
        BackgroundColor3 = Color3.fromRGB(13, 13, 17),
        BorderSizePixel = 0, Active = true,
    }, avGui)
    mkCorner(10, panel)
    mkStroke(Color3.fromRGB(50, 50, 65), 1, panel)

    local titleBar = mkFrame({
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = Color3.fromRGB(21, 21, 29),
        BorderSizePixel = 0,
    }, panel)
    mkCorner(10, titleBar)
    mkFrame({ Size = UDim2.new(1,0,0,10), Position = UDim2.new(0,0,1,-10),
        BackgroundColor3 = Color3.fromRGB(21,21,29), BorderSizePixel=0 }, titleBar)
    mkLabel({
        Size = UDim2.new(1,-10,1,0), Position = UDim2.new(0,10,0,0),
        BackgroundTransparency = 1, Text = "AIMVIEWER",
        TextColor3 = Color3.fromRGB(115,115,150), TextSize = 11,
        Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
    }, titleBar)

    -- drag
    do
        local drag, dstart, dpos = false, nil, nil
        titleBar.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                drag = true; dstart = inp.Position; dpos = panel.Position
            end
        end)
        titleBar.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
        end)
        UserInputService.InputChanged:Connect(function(inp)
            if drag and inp.UserInputType == Enum.UserInputType.MouseMovement then
                local d = inp.Position - dstart
                panel.Position = UDim2.new(dpos.X.Scale, dpos.X.Offset+d.X, dpos.Y.Scale, dpos.Y.Offset+d.Y)
            end
        end)
    end

    local nickBox = Instance.new("TextBox")
    nickBox.Size = UDim2.new(1, -100, 0, 24)
    nickBox.Position = UDim2.new(0, 8, 0, 36)
    nickBox.BackgroundColor3 = Color3.fromRGB(21,21,29)
    nickBox.Text = ""
    nickBox.PlaceholderText = "ник игрока..."
    nickBox.PlaceholderColor3 = Color3.fromRGB(80,80,100)
    nickBox.TextColor3 = Color3.fromRGB(210,210,232)
    nickBox.TextSize = 12
    nickBox.Font = Enum.Font.Gotham
    nickBox.BorderSizePixel = 0
    nickBox.ClearTextOnFocus = false
    nickBox.Parent = panel
    mkCorner(6, nickBox)
    mkStroke(Color3.fromRGB(40,40,55), 1, nickBox)
    local np = Instance.new("UIPadding"); np.PaddingLeft = UDim.new(0,6); np.Parent = nickBox

    local trackBtn = mkButton({
        Size = UDim2.new(0,40,0,24), Position = UDim2.new(1,-88,0,36),
        BackgroundColor3 = Color3.fromRGB(50,120,220),
        Text = "Track", TextColor3 = Color3.white, TextSize = 11,
        Font = Enum.Font.GothamBold, BorderSizePixel = 0,
    }, panel)
    mkCorner(6, trackBtn)

    local clearBtn = mkButton({
        Size = UDim2.new(0,40,0,24), Position = UDim2.new(1,-44,0,36),
        BackgroundColor3 = Color3.fromRGB(140,40,40),
        Text = "Clear", TextColor3 = Color3.white, TextSize = 11,
        Font = Enum.Font.GothamBold, BorderSizePixel = 0,
    }, panel)
    mkCorner(6, clearBtn)

    local statusLbl = mkLabel({
        Size = UDim2.new(1,-16,0,18), Position = UDim2.new(0,8,0,68),
        BackgroundTransparency = 1, Text = "Target: none",
        TextColor3 = Color3.fromRGB(115,115,150), TextSize = 11,
        Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
    }, panel)

    local avTarget = nil

    local function refreshStatus()
        if avTarget then
            statusLbl.Text = "Target: " .. avTarget
            statusLbl.TextColor3 = Color3.fromRGB(220,80,80)
        else
            statusLbl.Text = "Target: none"
            statusLbl.TextColor3 = Color3.fromRGB(115,115,150)
        end
    end

    trackBtn.MouseButton1Click:Connect(function()
        local nick = nickBox.Text:match("^%s*(.-)%s*$")
        if nick == "" then return end
        local found = findPlayerByName(nick)
        if found then
            avTarget = found.Name; refreshStatus()
        else
            statusLbl.Text = "не найден: " .. nick
            statusLbl.TextColor3 = Color3.fromRGB(180,180,50)
        end
    end)

    clearBtn.MouseButton1Click:Connect(function()
        avTarget = nil; refreshStatus()
    end)

    track(RunService.Heartbeat:Connect(function()
        panel.Visible = avEnabled()
    end))

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        local kCode = keyOf(Values[AV .. "AimViewer Key"] or "RightControl")
        if kCode and inp.KeyCode == kCode then
            Values[AV .. "AimViewer Enabled"] = not Values[AV .. "AimViewer Enabled"]
        end
    end))

    local selfTracer, targetTracer = nil, nil

    track(RunService.Heartbeat:Connect(function()
        if selfTracer   then selfTracer:Destroy();   selfTracer   = nil end
        if targetTracer then targetTracer:Destroy(); targetTracer = nil end
        if not avEnabled() then return end

        local char = lp.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                local handle = getHandle(char)
                local aim    = getAimPos(char, true)
                if handle and aim then
                    selfTracer = makeTracer(handle.Position, aim, "Bright green")
                end
            end
        end

        if avTarget then
            local tp = findPlayerByName(avTarget)
            if tp and tp.Character then
                local hum2 = tp.Character:FindFirstChildOfClass("Humanoid")
                if hum2 and hum2.Health > 0 then
                    local handle2 = getHandle(tp.Character)
                    local aim2    = getAimPos(tp.Character, false)
                    if handle2 and aim2 then
                        targetTracer = makeTracer(handle2.Position, aim2, "Bright red")
                    end
                end
            end
        end
    end))

    track({ Disconnect = function()
        if selfTracer   then pcall(function() selfTracer:Destroy()   end) end
        if targetTracer then pcall(function() targetTracer:Destroy() end) end
        pcall(function() avGui:Destroy() end)
    end })
end

-- ---------------------------------------------------------------- loader + start

local L = EXORA.Loader.new({ title = "silent aim", minTime = 2.5 })
local steps = {
    { "Checking executor", function()
        return "Executor: " .. table.concat({ identifyexecutor and identifyexecutor() or "unknown" }, " ")
    end, 0.5 },
    { "Preparing interface...", nil, 0.4 },
}
if L:Run(steps, 0, 28) then
    EXORA.Start(L, { id = "silentaim", pages = PAGES, features = features })
end
