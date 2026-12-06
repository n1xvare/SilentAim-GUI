local ENV = (getgenv and getgenv()) or _G
if ENV.EXORA and ENV.EXORA.Unload then pcall(ENV.EXORA.Unload) end
if ENV.__SAV2_DEAD then ENV.__SAV2_DEAD[1] = true end
local __SAV2_DEAD = {false}
ENV.__SAV2_DEAD = __SAV2_DEAD
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()
local T, S, K, D, B = EXORA.T, EXORA.S, EXORA.K, EXORA.D, EXORA.B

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
            T("Rapid Fire", false),
        }, right = {
            S("Extra Shots", 1, 1, 10, "x"),
        }},
        { name = "AimViewer", id = "AV", left = {
            T("AimViewer Enabled", true),
            K("AimViewer Key", "RightControl"),
            { t = "input", l = "Watch Target", ph = "player name..." },
        }, right = {} },
        { name = "Triggerbot", id = "TB", left = {
            T("Triggerbot Enabled", false),
            T("Hotkey Enable",       false),
            T("KO Check",            true),
            T("Melee Check",         true),
            T("ForceField Check",    true),
            T("Wall Check",          false),
            T("Magnetic FOV",        false),
            T("Kill Tracking",       false),
            T("Priority Only",       false),
            { t = "players", l = "Kill Targets", h = 200 },
            B("Clear Kill Targets", "Clear", function()
                local exora = (getgenv and getgenv() or _G).EXORA
                if exora and exora.STATUS then
                    for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
                        if exora.STATUS.get(p) == "enemy" then exora.STATUS.set(p, "neutral") end
                    end
                end
            end),
        }, right = {
            K("Triggerbot Key", "Z"),
            S("Delay (ms)",      100, 0, 1000, "ms"),
            S("Max Distance",    500, 50, 1000, " st"),
            D("Allowed Weapon", "Any", { "Any", "Revolver", "Double Barrel", "Tactical" }),
            D("Trigger Mode", "Toggle", { "Toggle", "Hold" }),
            S("Magnetic Radius", 100, 50, 500, " px"),
        }},
    }},
}

-- ---------------------------------------------------------------- game logic

local function features(ctx)
    local Values, track = ctx.Values, ctx.track
    local STATUS = ctx.STATUS or (ENV.EXORA and ENV.EXORA.STATUS)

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
    local function fov()        return Values[P .. "FOV"] or 250 end
    local function prediction() return (Values[P .. "Prediction"] or 140) / 1000 end

    local DM = "Aim/DMG/"
    local function rapidfire()  return Values[DM .. "Rapid Fire"] end
    local function extraShots() return Values[DM .. "Extra Shots"] or 1 end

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
                    -- rapid fire: fire N extra shots (table variant — shotgun)
                    if rapidfire() then
                        for i = 1, extraShots() do
                            old_nc(self, table.unpack(args, 1, args.n))
                        end
                    end
                    return old_nc(self, table.unpack(args, 1, args.n))
                end

                if args[1] == "ShootGun" and typeof(args[5]) == "Vector3" then
                    args[5] = target_pos; args[6] = target_part; args[7] = -dir
                    -- rapid fire: revolver variant
                    if rapidfire() then
                        for i = 1, extraShots() do
                            old_nc(self, table.unpack(args, 1, args.n))
                        end
                    end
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

        do
            local avName = (Values[AV .. "Watch Target"] or ""):match("^%s*(.-)%s*$")
            if avName ~= "" then
                local low = avName:lower()
                for _, tp in ipairs(Players:GetPlayers()) do
                    if tp == lp then continue end
                    if tp.Name:lower() == low or tp.DisplayName:lower() == low
                    or tp.Name:lower():find(low, 1, true) then
                        if tp.Character then
                            local hum2 = tp.Character:FindFirstChildOfClass("Humanoid")
                            if hum2 and hum2.Health > 0 then
                                local handle2 = getHandle(tp.Character)
                                local aim2    = getAimPos(tp.Character, false)
                                if handle2 and aim2 then
                                    targetTracer = makeTracer(handle2.Position, aim2, "Bright red")
                                end
                            end
                        end
                        break
                    end
                end
            end
        end
    end))

    track({ Disconnect = function()
        if selfTracer   then pcall(function() selfTracer:Destroy()   end) end
        if targetTracer then pcall(function() targetTracer:Destroy() end) end
    end })

    -- ── Triggerbot ────────────────────────────────────────────────────────────
    local TB = "Aim/TB/"
    local function tbEnabled()       return Values[TB .. "Triggerbot Enabled"] end
    local function tbHotkeyEn()      return Values[TB .. "Hotkey Enable"] end
    local function tbDelay()         return (Values[TB .. "Delay (ms)"] or 100) / 1000 end
    local function tbKoCheck()       return Values[TB .. "KO Check"] ~= false end
    local function tbMeleeCheck()    return Values[TB .. "Melee Check"] ~= false end
    local function tbFFCheck()       return Values[TB .. "ForceField Check"] ~= false end
    local function tbWallChk()       return Values[TB .. "Wall Check"] end
    local function tbMaxDist()       return Values[TB .. "Max Distance"] or 500 end
    local function tbMode()          return Values[TB .. "Trigger Mode"] or "Toggle" end
    local function tbAllowedWpn()    return Values[TB .. "Allowed Weapon"] or "Any" end
    local function tbMagnetic()      return Values[TB .. "Magnetic FOV"] end
    local function tbMagRadius()     return Values[TB .. "Magnetic Radius"] or 100 end
    local function tbKillTrack()     return Values[TB .. "Kill Tracking"] end
    local function tbPriorityOnly()  return Values[TB .. "Priority Only"] end

    local tbLastFire = 0
    local tbKeyHeld  = false

    local TB_MELEE = {"knife","bat","fist","food","burger","pizza","coffee","hotdog","sandwich","donut","brick","sword","dagger"}
    local function tbLpHasGun()
        local char = lp.Character
        if not char then return false end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if not tool then return false end
        local n = tool.Name:lower()
        for _, kw in ipairs(TB_MELEE) do
            if n:find(kw, 1, true) then return false end
        end
        return true
    end
    local function tbWallBlocked(char)
        local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        if not part then return true end
        local origin = workspace.CurrentCamera.CFrame.Position
        local dir = part.Position - origin
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local lc = lp.Character
        params.FilterDescendantsInstances = lc and {lc, char} or {char}
        params.IgnoreWater = true
        return workspace:Raycast(origin, dir, params) ~= nil
    end

    local tbFovCircle
    pcall(function()
        tbFovCircle               = Drawing.new("Circle")
        tbFovCircle.Visible       = false
        tbFovCircle.Thickness     = 2
        tbFovCircle.NumSides      = 48
        tbFovCircle.Color         = Color3.fromRGB(255, 255, 255)
        tbFovCircle.Filled        = false
        tbFovCircle.Transparency  = 0.35
    end)

    track(RunService.RenderStepped:Connect(function()
        if __SAV2_DEAD[1] then return end
        if not tbFovCircle then return end
        if tbEnabled() and tbMagnetic() then
            tbFovCircle.Position = UserInputService:GetMouseLocation()
            tbFovCircle.Radius   = tbMagRadius()
            tbFovCircle.Visible  = true
        else
            tbFovCircle.Visible = false
        end
    end))

    local function tbGetTarget()
        local t = mouse2.Target
        if not t then return nil end
        local char = t:FindFirstAncestorOfClass("Model")
        if not char then return nil end
        local p = Players:GetPlayerFromCharacter(char)
        if not p or p == lp then return nil end
        if tbPriorityOnly() then
            if not STATUS or STATUS.get(p) ~= "enemy" then return nil end
        end
        if tbFFCheck() and char:FindFirstChildOfClass("ForceField") then return nil end
        if not isAlive(char) then return nil end
        if tbKoCheck() then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and (hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead) then return nil end
            local be = char:FindFirstChild("BodyEffects")
            if be then
                local ko = be:FindFirstChild("K.O") or be:FindFirstChild("KO")
                if ko and ko.Value then return nil end
            end
        end
        local lc = lp.Character
        if lc then
            local myRoot = lc:FindFirstChild("HumanoidRootPart")
            local tRoot  = char:FindFirstChild("HumanoidRootPart")
            if myRoot and tRoot and (myRoot.Position - tRoot.Position).Magnitude > tbMaxDist() then return nil end
        end
        if tbWallChk() and tbWallBlocked(char) then return nil end
        if tbMeleeCheck() and not tbLpHasGun() then return nil end
        if tbMagnetic() then
            local cam = workspace.CurrentCamera
            local mousePos = UserInputService:GetMouseLocation()
            local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
            if part then
                local sc, on = cam:WorldToViewportPoint(part.Position)
                if not on or sc.Z <= 0 then return nil end
                local d = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
                if d > tbMagRadius() then return nil end
            end
        end
        local wpn = tbAllowedWpn()
        if wpn ~= "Any" then
            local lc2 = lp.Character
            local tool = lc2 and lc2:FindFirstChildWhichIsA("Tool")
            local n = tool and tool.Name:lower() or ""
            local ok = (wpn == "Revolver"     and n:find("revolver",1,true)) or
                       (wpn == "Double Barrel" and (n:find("double",1,true) or n:find("barrel",1,true))) or
                       (wpn == "Tactical"      and (n:find("tactical",1,true) or n:find("tact",1,true)))
            if not ok then return nil end
        end
        return p
    end

    local function tbGetTool()
        local char = lp.Character
        if not char then return nil end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if not tool then return nil end
        if tbMeleeCheck() then
            local n = tool.Name:lower()
            for _, kw in ipairs(TB_MELEE) do
                if n:find(kw, 1, true) then return nil end
            end
        end
        return tool
    end

    track(RunService.Heartbeat:Connect(function()
        if __SAV2_DEAD[1] then return end
        if not tbEnabled() then return end
        if tbMode() == "Hold" and not tbKeyHeld then return end
        local now = tick()
        local delay = tbDelay()
        if now - tbLastFire < delay then return end
        if not tbGetTarget() then return end
        local tool = tbGetTool()
        if not tool then return end
        tbLastFire = now
        task.delay(delay, function()
            if tbEnabled() and tbGetTarget() then tool:Activate() end
        end)
    end))

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if __SAV2_DEAD[1] then return end
        if gpe then return end
        local tbkCode = keyOf(Values[TB .. "Triggerbot Key"] or "Z")
        if tbkCode and inp.KeyCode == tbkCode then
            tbKeyHeld = true
            if tbMode() == "Toggle" and tbHotkeyEn() then
                Values[TB .. "Triggerbot Enabled"] = not Values[TB .. "Triggerbot Enabled"]
            end
        end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if __SAV2_DEAD[1] then return end
        local tbkCode = keyOf(Values[TB .. "Triggerbot Key"] or "Z")
        if tbkCode and inp.KeyCode == tbkCode then tbKeyHeld = false end
    end))

    -- kill tracking
    local tbLastHp     = 100
    local tbDead       = false
    local tbKillerSnap = nil

    track(RunService.Heartbeat:Connect(function()
        if __SAV2_DEAD[1] then return end
        if not tbKillTrack() then return end
        local char = lp.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        local hp = hum.Health

        if not tbDead and hp < 3 and tbLastHp > 10 then
            tbDead = true
            local myRoot = char:FindFirstChild("HumanoidRootPart")
            if myRoot then
                local best, bd = nil, math.huge
                for _, p in ipairs(Players:GetPlayers()) do
                    if p == lp then continue end
                    local pc = p.Character
                    local pr = pc and pc:FindFirstChild("HumanoidRootPart")
                    if not pr then continue end
                    local d = (myRoot.Position - pr.Position).Magnitude
                    if d < bd then best = p; bd = d end
                end
                if best then tbKillerSnap = best end
            end
        end

        if tbDead and hp > 50 then
            tbDead = false
            if tbKillerSnap then
                if STATUS then STATUS.set(tbKillerSnap, "enemy") end
                tbKillerSnap = nil
            end
        end

        tbLastHp = hp
    end))

    track({ Disconnect = function()
        if tbFovCircle then pcall(function() tbFovCircle:Remove() end) end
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
