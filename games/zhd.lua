local ENV = (getgenv and getgenv()) or _G
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()
local T, S, K, D = EXORA.T, EXORA.S, EXORA.K, EXORA.D

-- ---------------------------------------------------------------- menu rows

local PAGES = {
    { name = "Aim", id = "Aim", icon = "crosshair", tabs = {
        { name = "Silent Aim", id = "SA", left = {
            T("Silent Aim Enabled", false),
            T("Team Check",         true),
            T("Scatter (200 pts)",  true),
            T("Proximity to Mouse", true),
            T("Cluster Pellets",    false),
            T("Show FOV",           true),
        }, right = {
            D("SA Method", "ShootGun", { "MousePos", "ShootGun" }),
            S("FOV",        250,  50, 600, " px"),
            S("Prediction", 140,   0, 500, ""),
            K("Toggle Key", "RightAlt"),
            S("FOV Thickness", 1, 1, 3, ""),
            D("FOV Color", "Red", { "Red", "White", "Blue", "Green", "Gray" }),
        }},
        { name = "Damage", id = "DMG", left = {
            T("Rapid Fire", false),
        }, right = {
            S("Extra Shots", 1, 1, 10, "x"),
        }},
        { name = "AimViewer", id = "AV", left = {
            T("AimViewer Enabled", true),
            K("AimViewer Key", "RightControl"),
        }, right = {} },
        { name = "Checks", id = "CHK", left = {
            T("Wall Check",   false),
            T("KO Check",     true),
            T("Gun Check",    false),
            T("Friend Check", false),
            T("Crew Check",   false),
        }, right = {} },
    }},
    { name = "Visuals", id = "Vis", icon = "eye", tabs = {
        { name = "ESP", id = "ESP", left = {
            T("Box ESP",    true),
            T("Name",       true),
            T("Health Bar", true),
            T("Distance",   false),
            T("Tracers",    false),
        }, right = {
            D("Box Style", "Corner", { "Corner", "Full" }),
            T("Enemy Only", true),
        }},
    }},
    { name = "Settings", tabs = {
        { name = "Loader", id = "Loader", left = {
            T("Auto Rejoin", true, function(v)
                local genv = (getgenv and getgenv()) or _G
                if v then
                    pcall(delfile, "EXORA/auto_rejoin_off")
                    genv.EXORA_NO_QUEUE = nil
                else
                    if not (isfolder and isfolder("EXORA")) then pcall(makefolder, "EXORA") end
                    pcall(writefile, "EXORA/auto_rejoin_off", "1")
                    genv.EXORA_NO_QUEUE = true
                end
            end),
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
    local function fov()        return Values[P .. "FOV"] or 250 end
    local function prediction() return (Values[P .. "Prediction"] or 140) / 1000 end

    local DM = "Aim/DMG/"
    local function rapidfire()  return Values[DM .. "Rapid Fire"] end
    local function extraShots() return Values[DM .. "Extra Shots"] or 1 end
    local function saMethod()   return Values[P .. "SA Method"] or "ShootGun" end

    -- migrate stale SA Method value from old config (old Cyrillic strings)
    do local m = Values[P .. "SA Method"]; if m ~= "MousePos" and m ~= "ShootGun" then Values[P .. "SA Method"] = "ShootGun" end end

    local CHK = "Aim/CHK/"
    local function wallchk()   return Values[CHK .. "Wall Check"] end
    local function kochk()     return Values[CHK .. "KO Check"] end
    local function gunchk()    return Values[CHK .. "Gun Check"] end
    local function friendchk() return Values[CHK .. "Friend Check"] end
    local function crewchk()   return Values[CHK .. "Crew Check"] end

    -- в”Ђв”Ђ scatter: 200-point body sampling в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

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

    -- в”Ђв”Ђ targeting state в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

    local target_pos  = Vector3.zero
    local target_part = nil
    local target_char = nil
    local targeting   = false

    local function isAlive(char)
        local h = char and char:FindFirstChildOfClass("Humanoid")
        return h and h.Health > 0
    end

    local function wallBlocked(char)
        local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        if not part then return true end
        local origin = workspace.CurrentCamera.CFrame.Position
        local direction = part.Position - origin
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local lc = lp.Character
        params.FilterDescendantsInstances = lc and {lc, char} or {char}
        return workspace:Raycast(origin, direction, params) ~= nil
    end

    local function isKOd(char)
        for _, name in ipairs({"KO","Dead","IsKO","Ragdoll"}) do
            local v = char:FindFirstChild(name)
            if v and v:IsA("BoolValue") and v.Value then return true end
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        return hum ~= nil and hum:GetState() == Enum.HumanoidStateType.Physics
    end

    local function hasGun(char) return char:FindFirstChildWhichIsA("Tool") ~= nil end

    local function isFriend(player)
        local ok, r = pcall(function() return lp:IsFriendsWith(player.UserId) end)
        return ok and r == true
    end

    local function getCrewOf(p)
        for _, path in ipairs({{"Crew"},{"Data","Crew"},{"PlayerData","Crew"},{"leaderstats","Crew"}}) do
            local cur = p
            for _, n in ipairs(path) do cur = cur and cur:FindFirstChild(n) end
            if cur and typeof(cur.Value) == "string" and cur.Value ~= "" then return cur.Value end
        end
        return nil
    end

    local function sameCrew(player)
        local mc = getCrewOf(lp)
        return mc ~= nil and mc == getCrewOf(player)
    end

    local MELEE_FOOD = {"knife","bat","fist","food","burger","pizza","coffee","hotdog","sandwich","donut","brick"}
    local function lpHasGun()
        local char = lp.Character
        if not char then return false end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if not tool then return false end
        local n = tool.Name:lower()
        for _, kw in ipairs(MELEE_FOOD) do
            if n:find(kw, 1, true) then return false end
        end
        return true
    end

    -- FOV check against mouse position
    local function getTarget()
        if gunchk() and not lpHasGun() then return nil end
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        local best, bd = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            if teamcheck() and lp.Team ~= nil and lp.Team == p.Team then continue end
            local char = p.Character
            if not isAlive(char) then continue end
            if kochk()     and isKOd(char)   then continue end
            if friendchk() and isFriend(p)   then continue end
            if crewchk()   and sameCrew(p)   then continue end
            local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
            if not part then continue end
            local sc, on = cam:WorldToViewportPoint(part.Position)
            if not on then continue end
            local d = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
            if d < fov() and d < bd then best = p; bd = d end
        end
        if best and wallchk() and best.Character and wallBlocked(best.Character) then best = nil end
        return best
    end

    -- в”Ђв”Ђ FOV circle (follows mouse) в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

    local FOV_COLORS = {
        Red   = Color3.fromRGB(255, 70, 70),
        White = Color3.fromRGB(240, 240, 240),
        Blue  = Color3.fromRGB(80, 160, 255),
        Green = Color3.fromRGB(80, 220, 80),
        Gray  = Color3.fromRGB(130, 130, 130),
    }
    local function fovColor()    return FOV_COLORS[Values[P.."FOV Color"]] or FOV_COLORS.Red end
    local function fovThick()    return Values[P.."FOV Thickness"] or 1 end
    local function showFov()     return Values[P.."Show FOV"] ~= false end

    local circle, circleFill
    pcall(function()
        circleFill           = Drawing.new("Circle")
        circleFill.Visible   = false
        circleFill.Thickness = 1
        circleFill.NumSides  = 64
        circleFill.Color     = Color3.fromRGB(0, 0, 0)
        circleFill.Filled    = true
        circleFill.Transparency = 0.88

        circle           = Drawing.new("Circle")
        circle.Visible   = false
        circle.Thickness = 1.5
        circle.NumSides  = 64
        circle.Color     = Color3.fromRGB(130, 130, 130)
        circle.Filled    = false
    end)

    track(RunService.RenderStepped:Connect(function()
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        local showCircle = enabled() and showFov()
        if circle then
            circle.Position  = mousePos
            circle.Radius    = fov()
            circle.Thickness = fovThick()
            circle.Visible   = showCircle
        end
        if circleFill then
            circleFill.Position = mousePos
            circleFill.Radius   = fov()
            circleFill.Visible  = showCircle
        end
        if not enabled() then
            targeting = false; target_char = nil
            if circle then circle.Color = fovColor() end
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
                    if circle then circle.Color = Color3.fromRGB(255, 70, 70) end
                    return
                end
            else
                local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
                local root = char:FindFirstChild("HumanoidRootPart")
                if part then
                    local vel = root and root.AssemblyLinearVelocity or Vector3.zero
                    target_pos = part.Position + vel * prediction()
                    target_part = part; targeting = true
                    if circle then circle.Color = Color3.fromRGB(255, 70, 70) end
                    return
                end
            end
        end
        targeting = false; target_char = nil
        if circle then circle.Color = fovColor() end
    end))

    -- в”Ђв”Ђ beam redirect (cluster mode only) в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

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

    -- в”Ђв”Ђ mouse remote + gun hook в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

    local mouse_remote = nil
    local mouse_arg    = nil
    local gun_conn     = nil

    local function connectGun(tool)
        if gun_conn then gun_conn:Disconnect(); gun_conn = nil end
        gun_conn = tool.Activated:Connect(function()
            if enabled() and targeting and mouse_remote and saMethod() == "MousePos" then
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

    -- в”Ђв”Ђ __namecall hook в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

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
            if enabled() and targeting and saMethod() == "ShootGun" then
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
                    -- rapid fire: fire N extra shots (table variant вЂ” shotgun)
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
                    if rapidfire() then
                        for i = 1, extraShots() do
                            old_nc(self, table.unpack(args, 1, args.n))
                        end
                    end
                    return old_nc(self, table.unpack(args, 1, args.n))
                end
            end
        end
        return old_nc(self, ...)
    end)
    setreadonly(mt, true)


    -- ── ESP ──────────────────────────────────────────────────────────────────

    local EV = "Visuals/ESP/"
    local function espBox()      return Values[EV.."Box ESP"] end
    local function espName()     return Values[EV.."Name"] end
    local function espHealth()   return Values[EV.."Health Bar"] end
    local function espDist()     return Values[EV.."Distance"] end
    local function espTracers()  return Values[EV.."Tracers"] end
    local function espBoxStyle() return Values[EV.."Box Style"] or "Corner" end
    local function espEnemOnly() return Values[EV.."Enemy Only"] ~= false end

    local espObjs = {}

    local function newLine(col, t)
        local l = Drawing.new("Line"); l.Visible = false
        l.Color = col or Color3.fromRGB(255,70,70); l.Thickness = t or 1; return l
    end
    local function newText(sz)
        local t = Drawing.new("Text"); t.Visible = false
        t.Size = sz or 11; t.Color = Color3.fromRGB(255,255,255)
        t.Font = Drawing.Fonts.UI; t.Outline = true
        t.OutlineColor = Color3.fromRGB(0,0,0); t.Center = true
        return t
    end
    local function newSquare(col, filled, trans)
        local s = Drawing.new("Square"); s.Visible = false
        s.Color = col or Color3.fromRGB(0,0,0); s.Filled = filled or false
        s.Transparency = trans or 1; return s
    end

    local function makeESPObj()
        local obj = { corners = {} }
        for i = 1, 16 do  -- 8 black outline + 8 colored
            obj.corners[i] = newLine()
        end
        obj.boxOut  = newSquare(Color3.fromRGB(0,0,0), false)
        obj.box     = newSquare(Color3.fromRGB(255,70,70), false)
        obj.boxFill = newSquare(Color3.fromRGB(0,0,0), true, 0.4)
        obj.name    = newText(11)
        obj.dist    = newText(10)
        obj.hbBg    = newSquare(Color3.fromRGB(0,0,0), true, 0.5)
        obj.hb      = newSquare(Color3.fromRGB(80,220,80), true)
        obj.tracer  = newLine(Color3.fromRGB(255,70,70))
        return obj
    end

    local function hideESPObj(obj)
        for _, l in ipairs(obj.corners) do l.Visible = false end
        obj.boxOut.Visible = false; obj.box.Visible = false; obj.boxFill.Visible = false
        obj.name.Visible = false; obj.dist.Visible = false
        obj.hbBg.Visible = false; obj.hb.Visible = false; obj.tracer.Visible = false
    end
    local function removeESPObj(obj)
        local function rm(d) if d then pcall(function() d:Remove() end) end end
        for _, l in ipairs(obj.corners) do rm(l) end
        rm(obj.boxOut); rm(obj.box); rm(obj.boxFill)
        rm(obj.name); rm(obj.dist); rm(obj.hbBg); rm(obj.hb); rm(obj.tracer)
    end

    local function getESPColor(p)
        if lp.Team and p.Team and lp.Team == p.Team then
            return Color3.fromRGB(80, 160, 255)
        end
        return Color3.fromRGB(255, 70, 70)
    end

    local function get2DBounds(char)
        local cam  = workspace.CurrentCamera
        local root = char:FindFirstChild("HumanoidRootPart")
        local head = char:FindFirstChild("Head")
        if not root then return nil end
        local topSc, onT = cam:WorldToViewportPoint((head or root).Position + Vector3.new(0, 0.7, 0))
        local botSc      = cam:WorldToViewportPoint(root.Position + Vector3.new(0, -3.0, 0))
        if not onT or topSc.Z < 0 then return nil end
        local h = math.abs(botSc.Y - topSc.Y)
        if h < 5 then return nil end
        local w  = h * 0.55
        local cx = (topSc.X + botSc.X) * 0.5
        return { x = cx - w*0.5, y = topSc.Y, w = w, h = h, cx = cx }
    end

    local function updateESPObj(obj, p)
        local char  = p.Character
        local hum   = char and char:FindFirstChildOfClass("Humanoid")
        local root  = char and char:FindFirstChild("HumanoidRootPart")
        local bounds = char and get2DBounds(char)
        if not bounds then hideESPObj(obj); return end

        local hp    = hum and hum.Health or 0
        local maxHp = hum and hum.MaxHealth or 100
        local hpF   = maxHp > 0 and math.clamp(hp / maxHp, 0, 1) or 0
        local col   = getESPColor(p)
        local cam   = workspace.CurrentCamera
        local d3    = root and math.floor((cam.CFrame.Position - root.Position).Magnitude) or 0

        local x, y, w, h = bounds.x, bounds.y, bounds.w, bounds.h

        -- Box
        if espBox() then
            if espBoxStyle() == "Corner" then
                obj.box.Visible = false; obj.boxOut.Visible = false; obj.boxFill.Visible = false
                local cw, ch = w * 0.26, h * 0.22
                local function sc(i, ax, ay, bx, by, thick, color)
                    local l = obj.corners[i]
                    l.From = Vector2.new(ax, ay); l.To = Vector2.new(bx, by)
                    l.Thickness = thick; l.Color = color; l.Visible = true
                end
                -- Black outline (thicker lines drawn first)
                sc(1,  x,   y,   x+cw, y,     3, Color3.fromRGB(0,0,0))
                sc(2,  x,   y,   x,   y+ch,   3, Color3.fromRGB(0,0,0))
                sc(3,  x+w, y,   x+w-cw, y,   3, Color3.fromRGB(0,0,0))
                sc(4,  x+w, y,   x+w, y+ch,   3, Color3.fromRGB(0,0,0))
                sc(5,  x,   y+h, x+cw, y+h,   3, Color3.fromRGB(0,0,0))
                sc(6,  x,   y+h, x,   y+h-ch, 3, Color3.fromRGB(0,0,0))
                sc(7,  x+w, y+h, x+w-cw, y+h, 3, Color3.fromRGB(0,0,0))
                sc(8,  x+w, y+h, x+w, y+h-ch, 3, Color3.fromRGB(0,0,0))
                -- Colored lines on top
                sc(9,  x,   y,   x+cw, y,     1.5, col)
                sc(10, x,   y,   x,   y+ch,   1.5, col)
                sc(11, x+w, y,   x+w-cw, y,   1.5, col)
                sc(12, x+w, y,   x+w, y+ch,   1.5, col)
                sc(13, x,   y+h, x+cw, y+h,   1.5, col)
                sc(14, x,   y+h, x,   y+h-ch, 1.5, col)
                sc(15, x+w, y+h, x+w-cw, y+h, 1.5, col)
                sc(16, x+w, y+h, x+w, y+h-ch, 1.5, col)
            else
                for _, l in ipairs(obj.corners) do l.Visible = false end
                obj.boxOut.Position = Vector2.new(x-1, y-1); obj.boxOut.Size = Vector2.new(w+2, h+2)
                obj.boxOut.Thickness = 3; obj.boxOut.Visible = true
                obj.box.Position = Vector2.new(x, y); obj.box.Size = Vector2.new(w, h)
                obj.box.Color = col; obj.box.Thickness = 1.5; obj.box.Visible = true
                obj.boxFill.Position = Vector2.new(x, y); obj.boxFill.Size = Vector2.new(w, h)
                obj.boxFill.Color = col; obj.boxFill.Transparency = 0.1; obj.boxFill.Visible = true
            end
        else
            for _, l in ipairs(obj.corners) do l.Visible = false end
            obj.box.Visible = false; obj.boxOut.Visible = false; obj.boxFill.Visible = false
        end

        -- Name
        if espName() then
            obj.name.Text = p.Name; obj.name.Color = col
            obj.name.Position = Vector2.new(x + w*0.5, y - 15); obj.name.Visible = true
        else obj.name.Visible = false end

        -- Distance
        if espDist() then
            obj.dist.Text = d3 .. "m"; obj.dist.Color = Color3.fromRGB(200,200,200)
            obj.dist.Position = Vector2.new(x + w*0.5, y + h + 2); obj.dist.Visible = true
        else obj.dist.Visible = false end

        -- Health bar (left side)
        if espHealth() then
            local bx, bw = x - 6, 3
            obj.hbBg.Position = Vector2.new(bx - 1, y - 1); obj.hbBg.Size = Vector2.new(bw + 2, h + 2)
            obj.hbBg.Visible  = true
            local fillH = h * hpF
            obj.hb.Color    = Color3.fromRGB(math.floor(255*(1-hpF)), math.floor(220*hpF), 0)
            obj.hb.Position = Vector2.new(bx, y + h - fillH); obj.hb.Size = Vector2.new(bw, fillH)
            obj.hb.Visible  = true
        else obj.hbBg.Visible = false; obj.hb.Visible = false end

        -- Tracer
        if espTracers() then
            local vp = workspace.CurrentCamera.ViewportSize
            obj.tracer.From = Vector2.new(vp.X * 0.5, vp.Y)
            if root then
                local rs = workspace.CurrentCamera:WorldToViewportPoint(root.Position)
                obj.tracer.To = Vector2.new(rs.X, rs.Y)
            end
            obj.tracer.Color = col; obj.tracer.Transparency = 0.4; obj.tracer.Visible = true
        else obj.tracer.Visible = false end
    end

    track(RunService.Heartbeat:Connect(function()
        local anyESP = espBox() or espName() or espHealth() or espDist() or espTracers()
        for name, obj in pairs(espObjs) do
            if not Players:FindFirstChild(name) then removeESPObj(obj); espObjs[name] = nil end
        end
        if not anyESP then
            for _, obj in pairs(espObjs) do hideESPObj(obj) end; return
        end
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            if not espObjs[p.Name] then espObjs[p.Name] = makeESPObj() end
            if espEnemOnly() and lp.Team ~= nil and p.Team == lp.Team then
                hideESPObj(espObjs[p.Name]); continue
            end
            updateESPObj(espObjs[p.Name], p)
        end
    end))
    track({ Disconnect = function()
        setreadonly(mt, false); mt.__namecall = old_nc; mt.__index = old_idx; setreadonly(mt, true)
        if circle then pcall(function() circle:Remove() end) end
        if circleFill then pcall(function() circleFill:Remove() end) end
        for _, obj in pairs(espObjs) do removeESPObj(obj) end; espObjs = {}
    end })

    -- в”Ђв”Ђ toggle keybind в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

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
    nickBox.PlaceholderText = "РЅРёРє РёРіСЂРѕРєР°..."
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
            statusLbl.Text = "РЅРµ РЅР°Р№РґРµРЅ: " .. nick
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

local L = EXORA.Loader.new({ title = "ZHD", minTime = 2.5 })
local steps = {
    { "Checking executor", function()
        return "Executor: " .. table.concat({ identifyexecutor and identifyexecutor() or "unknown" }, " ")
    end, 0.5 },
    { "Preparing interface...", nil, 0.4 },
}
if L:Run(steps, 0, 28) then
    EXORA.Start(L, { id = "zhd", pages = PAGES, features = features })
end


