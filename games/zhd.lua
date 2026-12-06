local ENV = (getgenv and getgenv()) or _G
-- properly unload old instance: disconnects all connections, destroys GUI+OV+Drawing objects
if ENV.EXORA and ENV.EXORA.Unload then pcall(ENV.EXORA.Unload) end
-- belt+suspenders: kill old heartbeats even if Unload failed
if ENV.__ZHD_DEAD then ENV.__ZHD_DEAD[1] = true end
local __ZHD_DEAD = {false}
ENV.__ZHD_DEAD = __ZHD_DEAD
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
            T("Damage Boost", false),
        }, right = {
            S("Damage Mult", 2, 2, 10, "x"),
        }},
        { name = "Rapid Fire", id = "RF", left = {
            T("Server RF",   false),
            T("Auto Fire",   false),
        }, right = {
            S("Extra Shots",    5,  1,  20, "x"),
            S("AF Delay (ms)", 10,  1, 100, "ms"),
        }},
        { name = "AimViewer", id = "AV", left = {
            T("AimViewer Enabled", true),
            K("AimViewer Key", "RightControl"),
        }, right = {} },
        { name = "Triggerbot", id = "TB", left = {
            T("Triggerbot Enabled", false),
            T("Hotkey Enable",       false),
            T("KO Check",            true),
            T("Melee Check",         true),
            T("ForceField Check",    true),
            T("Wall Check",          false),
            T("Tool Check",          false),
            T("Magnetic FOV",        false),
            T("Kill Tracking",       false),
            T("Priority Only",       false),
            T("Show Kill List",      false),
        }, right = {
            K("Triggerbot Key", "Z"),
            S("Delay (ms)",      100, 0, 1000, "ms"),
            S("Max Distance",    500, 50, 1000, " st"),
            D("Allowed Weapon", "Any", { "Any", "Revolver", "Double Barrel", "Tactical" }),
            D("Trigger Mode", "Toggle", { "Toggle", "Hold" }),
            S("Magnetic Radius", 100, 50, 500, " px"),
        }},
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
    local RF = "Aim/RF/"
    local function rapidfire()  return Values[RF .. "Server RF"] end
    local function extraShots() return Values[RF .. "Extra Shots"] or 5 end
    local function dmgBoost()   return Values[DM .. "Damage Boost"] end
    local function dmgMult()    return dmgBoost() and (Values[DM .. "Damage Mult"] or 2) or 1 end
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

    local function isKOd(p)
        -- workspace.Players.<name>.BodyEffects["K.O"] BoolValue
        local char = p.Character
        if not char then return false end
        local be = workspace:FindFirstChild("Players") and workspace.Players:FindFirstChild(p.Name)
        if not be then be = char end
        local bodyFx = be:FindFirstChild("BodyEffects") or char:FindFirstChild("BodyEffects")
        if bodyFx then
            local ko = bodyFx:FindFirstChild("K.O")
            if ko and ko:IsA("BoolValue") then return ko.Value end
        end
        return false
    end

    local function hasGun(char) return char:FindFirstChildWhichIsA("Tool") ~= nil end

    local function isFriend(player)
        local ok, r = pcall(function() return lp:IsFriendsWith(player.UserId) end)
        return ok and r == true
    end

    local function getCrewOf(p)
        -- Players.<name>.DataFolder.Information.Crew StringValue
        local df = p:FindFirstChild("DataFolder")
        if df then
            local info = df:FindFirstChild("Information")
            if info then
                local crew = info:FindFirstChild("Crew")
                if crew and crew:IsA("StringValue") and crew.Value ~= "" then
                    return crew.Value
                end
            end
        end
        return nil
    end

    local function sameCrew(player)
        local mc = getCrewOf(lp)
        if mc == nil or mc == "" then return false end
        local tc = getCrewOf(player)
        return tc ~= nil and tc ~= "" and mc == tc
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

    -- FOV check: proximity()=true → closest to crosshair; false → closest to local player physically
    local function getTarget()
        if gunchk() and not lpHasGun() then return nil end
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        local lpChar   = lp.Character
        local lpRoot   = lpChar and lpChar:FindFirstChild("HumanoidRootPart")
        local byMouse  = proximity()
        local best, bd = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            if teamcheck() and lp.Team ~= nil and lp.Team == p.Team then continue end
            local char = p.Character
            if not isAlive(char) then continue end
            if kochk()     and isKOd(p)      then continue end
            if friendchk() and isFriend(p)   then continue end
            if crewchk()   and sameCrew(p)   then continue end
            local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
            if not part then continue end
            if byMouse then
                -- proximity to mouse cursor (screen-space)
                local sc, on = cam:WorldToViewportPoint(part.Position)
                if not on then continue end
                local d = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
                if d < fov() and d < bd then
                    -- also check on-screen (Z>0)
                    if sc.Z > 0 then best = p; bd = d end
                end
            else
                -- proximity to local player (world-space) — still must be within FOV on screen
                local sc, on = cam:WorldToViewportPoint(part.Position)
                if not on or sc.Z <= 0 then continue end
                local screenD = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
                if screenD >= fov() then continue end
                if lpRoot then
                    local wd = (part.Position - lpRoot.Position).Magnitude
                    if wd < bd then best = p; bd = wd end
                else
                    if screenD < bd then best = p; bd = screenD end
                end
            end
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

    local circle, circleOutline
    pcall(function()
        circleOutline           = Drawing.new("Circle")
        circleOutline.Visible   = false
        circleOutline.Thickness = 3
        circleOutline.NumSides  = 26
        circleOutline.Color     = Color3.fromRGB(0, 0, 0)
        circleOutline.Filled    = false

        circle           = Drawing.new("Circle")
        circle.Visible   = false
        circle.Thickness = 1
        circle.NumSides  = 26
        circle.Color     = Color3.fromRGB(255, 70, 70)
        circle.Filled    = false
    end)

    track(RunService.RenderStepped:Connect(function()
        if __ZHD_DEAD[1] then return end
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        local showCircle = enabled() and showFov()
        if circle then
            circle.Position  = mousePos
            circle.Radius    = fov()
            circle.Thickness = fovThick()
            circle.Visible   = showCircle
        end
        if circleOutline then
            circleOutline.Position = mousePos
            circleOutline.Radius   = fov()
            circleOutline.Visible  = showCircle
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
        if method ~= "FireServer" or checkcaller() then
            return old_nc(self, ...)
        end
        local args = table.pack(...)
        if typeof(args[1]) == "string" and typeof(args[2]) == "Vector3" and not mouse_remote then
            mouse_remote = self; mouse_arg = args[1]
            warn("[SA] MousePos remote:", self.Name, "/", args[1])
        end
        local isShootGun = args[1] == "ShootGun"
        local isBackdoor = args[1] == "backdoor"
        if enabled() and targeting and saMethod() == "ShootGun" then
            local origin = workspace.CurrentCamera.CFrame.Position
            local dir    = (target_pos - origin).Unit
            if isShootGun and type(args[4]) == "table" then
                for _, b in ipairs(args[4]) do
                    if type(b) == "table" then
                        b.Result1 = target_pos; b.Result2 = target_part; b.Result3 = -dir
                        if b.AimPosition ~= nil then b.AimPosition = target_pos end
                    end
                end
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    for i = 1, extraShots() do old_nc(self, table.unpack(args, 1, args.n)) end
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            if isShootGun and typeof(args[5]) == "Vector3" then
                args[5] = target_pos; args[6] = target_part; args[7] = -dir
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    for i = 1, extraShots() do old_nc(self, table.unpack(args, 1, args.n)) end
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            if isBackdoor and typeof(args[5]) == "Vector3" then
                args[5] = target_pos; args[6] = target_part; args[7] = -dir
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    for i = 1, extraShots() do old_nc(self, table.unpack(args, 1, args.n)) end
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
        end
        if (isShootGun or isBackdoor) then
            local mult = dmgMult()
            if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
            if rapidfire() then
                for i = 1, extraShots() do old_nc(self, table.unpack(args, 1, args.n)) end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            if mult > 1 then
                return old_nc(self, table.unpack(args, 1, args.n))
            end
        end
        return old_nc(self, ...)
    end)
    setreadonly(mt, true)


    -- ── Auto Fire (gist RF v2: MB1 hold → tool:Activate() per Heartbeat) ───────
    local function autoFire()  return Values[RF .. "Auto Fire"] end
    local function afDelay()   return (Values[RF .. "AF Delay (ms)"] or 10) / 1000 end

    local afDown    = false
    local afLastFire = 0

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then afDown = true end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then afDown = false end
    end))
    track(RunService.Heartbeat:Connect(function()
        if __ZHD_DEAD[1] then return end
        if not autoFire() or not afDown then return end
        local now = tick()
        if now - afLastFire < afDelay() then return end
        local char = lp.Character
        if not char then return end
        local tool = char:FindFirstChildOfClass("Tool")
        if not tool then return end
        afLastFire = now
        tool:Activate()
    end))

    -- ── ESP (juju style) ──────────────────────────────────────────────────────

    local EV = "Vis/ESP/"
    local function espBox()      return Values[EV.."Box ESP"] end
    local function espName()     return Values[EV.."Name"] end
    local function espHealth()   return Values[EV.."Health Bar"] end
    local function espDist()     return Values[EV.."Distance"] end
    local function espTracers()  return Values[EV.."Tracers"] end
    local function espBoxStyle() return Values[EV.."Box Style"] or "Corner" end
    local function espEnemOnly() return Values[EV.."Enemy Only"] ~= false end

    local espObjs = {}

    -- juju formula: UpperTorso ± 0.5 → multiply by 6/4
    local function get2DBounds(char)
        local cam = workspace.CurrentCamera
        local hrp = char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil end
        local above, onScreen = cam:WorldToViewportPoint(hrp.Position + Vector3.new(0, 0.5, 0))
        if not onScreen or above.Z < 0 then return nil end
        local below = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 0.5, 0))
        local div = below.Y - above.Y
        if div <= 0 then return nil end
        local ys = div * 6; local xs = div * 4
        return { x = below.X - xs*0.5, y = below.Y - ys*0.5, w = xs, h = ys }
    end

    local function newDraw(cls, props)
        local ok, d = pcall(Drawing.new, cls)
        if not ok then return nil end
        for k, v in pairs(props) do pcall(function() d[k] = v end) end
        return d
    end

    local function makeESPObj()
        local W = Color3.fromRGB(255,255,255)
        local BK = Color3.fromRGB(0,0,0)
        return {
            -- box: outer outline (black 3px) + inner colored (1px)
            box_outline = newDraw("Square", {Filled=false, Color=BK,  Thickness=3, ZIndex=1, Visible=false}),
            box         = newDraw("Square", {Filled=false, Color=W,   Thickness=1, ZIndex=2, Visible=false}),
            fill        = newDraw("Square", {Filled=true,  Color=BK,  ZIndex=1, Visible=false}),
            -- name: Size 11, UI font, centered, outline
            name = newDraw("Text", {Size=11, Font=2, Color=W, Outline=true, Center=true, Visible=false}),
            -- tool/dist: Size 9, Mono font
            dist = newDraw("Text", {Size=9, Font=3, Color=Color3.fromRGB(200,200,200), Outline=true, Center=true, Visible=false}),
            -- health bar: 1px wide bar + 3px wide black outline (juju style)
            hb_outline = newDraw("Square", {Filled=true, Color=BK, ZIndex=1, Visible=false}),
            hb         = newDraw("Square", {Filled=true, Color=Color3.fromRGB(0,255,0), ZIndex=2, Visible=false}),
            -- tracer
            tracer = newDraw("Line", {Color=W, Thickness=1, Visible=false}),
            -- corners (16: 8 black outline + 8 colored)
            corners = (function()
                local t = {}
                for i=1,16 do t[i] = newDraw("Line", {Color=BK, Thickness=1, Visible=false}) end
                return t
            end)(),
        }
    end

    local function hideESPObj(o)
        if not o then return end
        local function h(d) if d then d.Visible = false end end
        h(o.box_outline); h(o.box); h(o.fill); h(o.name); h(o.dist)
        h(o.hb_outline); h(o.hb); h(o.tracer)
        for _, l in ipairs(o.corners or {}) do h(l) end
    end
    local function removeESPObj(o)
        if not o then return end
        local function r(d) if d then pcall(function() d:Remove() end) end end
        r(o.box_outline); r(o.box); r(o.fill); r(o.name); r(o.dist)
        r(o.hb_outline); r(o.hb); r(o.tracer)
        for _, l in ipairs(o.corners or {}) do r(l) end
    end

    local function getESPColor(p)
        if lp.Team and p.Team and lp.Team == p.Team then return Color3.fromRGB(80,160,255) end
        return Color3.fromRGB(255,70,70)
    end

    local function updateESPObj(o, p)
        local char  = p.Character
        local b     = char and get2DBounds(char)
        if not b then hideESPObj(o); return end

        local hum   = char:FindFirstChildOfClass("Humanoid")
        local root  = char:FindFirstChild("HumanoidRootPart")
        local hp    = hum and hum.Health    or 0
        local maxHp = hum and hum.MaxHealth or 100
        local hpF   = maxHp > 0 and math.clamp(hp/maxHp, 0, 1) or 0
        local col   = getESPColor(p)
        local cam   = workspace.CurrentCamera
        local d3    = root and math.floor((cam.CFrame.Position - root.Position).Magnitude) or 0
        local x, y, w, h = b.x, b.y, b.w, b.h

        -- Box
        if espBox() then
            if espBoxStyle() == "Corner" then
                o.box.Visible = false; o.box_outline.Visible = false; o.fill.Visible = false
                local cw, ch = w*0.26, h*0.22
                local function sc(i, ax, ay, bx, by, t, c)
                    local l = o.corners[i]; if not l then return end
                    l.From=Vector2.new(ax,ay); l.To=Vector2.new(bx,by)
                    l.Thickness=t; l.Color=c; l.Visible=true
                end
                local BK = Color3.fromRGB(0,0,0)
                -- black outline corners (Thickness 3)
                sc(1,x,y,x+cw,y,3,BK);    sc(2,x,y,x,y+ch,3,BK)
                sc(3,x+w,y,x+w-cw,y,3,BK);sc(4,x+w,y,x+w,y+ch,3,BK)
                sc(5,x,y+h,x+cw,y+h,3,BK);sc(6,x,y+h,x,y+h-ch,3,BK)
                sc(7,x+w,y+h,x+w-cw,y+h,3,BK);sc(8,x+w,y+h,x+w,y+h-ch,3,BK)
                -- colored corners (Thickness 1.5)
                sc(9,x,y,x+cw,y,1.5,col);    sc(10,x,y,x,y+ch,1.5,col)
                sc(11,x+w,y,x+w-cw,y,1.5,col);sc(12,x+w,y,x+w,y+ch,1.5,col)
                sc(13,x,y+h,x+cw,y+h,1.5,col);sc(14,x,y+h,x,y+h-ch,1.5,col)
                sc(15,x+w,y+h,x+w-cw,y+h,1.5,col);sc(16,x+w,y+h,x+w,y+h-ch,1.5,col)
            else
                for _, l in ipairs(o.corners) do l.Visible = false end
                -- outer black outline (+2px each side)
                o.box_outline.Position=Vector2.new(x-1,y-1); o.box_outline.Size=Vector2.new(w+2,h+2)
                o.box_outline.Visible=true
                -- inner colored box
                o.box.Position=Vector2.new(x,y); o.box.Size=Vector2.new(w,h)
                o.box.Color=col; o.box.Visible=true
                -- fill
                o.fill.Position=Vector2.new(x,y); o.fill.Size=Vector2.new(w,h)
                o.fill.Color=col; o.fill.Transparency=0.1; o.fill.Visible=true
            end
        else
            for _, l in ipairs(o.corners) do l.Visible=false end
            o.box.Visible=false; o.box_outline.Visible=false; o.fill.Visible=false
        end

        -- Name above box
        if espName() and o.name then
            o.name.Text = p.Name; o.name.Color = col
            o.name.Position = Vector2.new(x + w*0.5, y - (o.name.TextBounds.Y or 14) - 4)
            o.name.Visible = true
        elseif o.name then o.name.Visible = false end

        -- Distance
        if espDist() and o.dist then
            o.dist.Text = d3.."m"
            o.dist.Position = Vector2.new(x + w*0.5, y + h + 3)
            o.dist.Visible = true
        elseif o.dist then o.dist.Visible = false end

        -- Health bar (juju: 1px wide, left side, black 3px outline)
        if espHealth() then
            local bx = x - 6
            local fillH = h * hpF
            -- outline: 3px wide, full height + 6px
            o.hb_outline.Position=Vector2.new(bx-1, y-3); o.hb_outline.Size=Vector2.new(3, h+6); o.hb_outline.Visible=true
            -- bar: 1px wide, fills from bottom
            local hpCol = Color3.fromRGB(math.floor(255*(1-hpF)), math.floor(220*hpF), 0)
            o.hb.Color=hpCol; o.hb.Position=Vector2.new(bx, y+h-fillH); o.hb.Size=Vector2.new(1, fillH+4); o.hb.Visible=true
        else o.hb_outline.Visible=false; o.hb.Visible=false end

        -- Tracer
        if espTracers() and o.tracer and root then
            local vp = workspace.CurrentCamera.ViewportSize
            local rs = workspace.CurrentCamera:WorldToViewportPoint(root.Position)
            o.tracer.From=Vector2.new(vp.X*0.5, vp.Y); o.tracer.To=Vector2.new(rs.X, rs.Y)
            o.tracer.Color=col; o.tracer.Transparency=0.4; o.tracer.Visible=true
        elseif o.tracer then o.tracer.Visible=false end
    end

    track(RunService.Heartbeat:Connect(function()
        if __ZHD_DEAD[1] then return end
        local anyESP = espBox() or espName() or espHealth() or espDist() or espTracers()
        for pName, obj in pairs(espObjs) do
            if not Players:FindFirstChild(pName) then removeESPObj(obj); espObjs[pName]=nil end
        end
        if not anyESP then for _, obj in pairs(espObjs) do hideESPObj(obj) end; return end
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            if not espObjs[p.Name] then espObjs[p.Name] = makeESPObj() end
            if espEnemOnly() and lp.Team ~= nil and p.Team == lp.Team then hideESPObj(espObjs[p.Name]); continue end
            updateESPObj(espObjs[p.Name], p)
        end
    end))
    track({ Disconnect = function()
        setreadonly(mt, false); mt.__namecall = old_nc; mt.__index = old_idx; setreadonly(mt, true)
        if circle then pcall(function() circle:Remove() end) end
        if circleOutline then pcall(function() circleOutline:Remove() end) end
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

    -- AimViewer overlay — EXORA-styled glass panel inside EXORA_OV
    local OV  = ENV.EXORA_OV
    local cn  = ctx.new
    local rg  = ctx.reg
    local tf  = ctx.setFont
    local cc  = ctx.corner

    local panel = OV.glass("Frame", {
        Size = UDim2.fromOffset(260, 108),
        AnchorPoint = Vector2.new(0, 0),
        Active = true, ClipsDescendants = true,
    }, OV.gui, 10)

    local titleBar = cn("Frame", { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1 }, panel)
    OV.lbl(titleBar, 10, "sub", Enum.FontWeight.Bold, {
        Text = "AIMVIEWER",
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -38, 1, 0),
        AutomaticSize = Enum.AutomaticSize.None,
        TextXAlignment = Enum.TextXAlignment.Left,
    })

    local avGrip = OV.gripBtn(panel)
    avGrip.Position = UDim2.new(1, -26, 0, 4)
    local avDragW = OV.drag(panel, titleBar, "AimViewer", avGrip, {
        zones = {"right", "left", "top_right", "bottom_right"}
    })

    local nickBox = cn("TextBox", {
        Position = UDim2.fromOffset(10, 36), Size = UDim2.fromOffset(166, 22),
        Text = "", PlaceholderText = "ник игрока...",
        TextSize = 11, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
    }, panel)
    cc(nickBox, 7)
    rg(nickBox, "BackgroundColor3", "ctrl"); rg(nickBox, "BackgroundTransparency", "ctrlT")
    rg(nickBox, "TextColor3", "text"); rg(nickBox, "PlaceholderColor3", "sub"); tf(nickBox)
    cn("UIPadding", { PaddingLeft = UDim.new(0, 8) }, nickBox)
    local nickBoxStroke = cn("UIStroke", { Thickness = 1 }, nickBox)
    rg(nickBoxStroke, "Color", "ctrlStroke"); rg(nickBoxStroke, "Transparency", "ctrlStrokeT")
    track(nickBox.Focused:Connect(function() ctx.tw(nickBoxStroke, { Color = OV.col("purple"), Transparency = 0.15 }, 0.15) end))
    track(nickBox.FocusLost:Connect(function() ctx.tw(nickBoxStroke, { Color = OV.col("ctrlStroke"), Transparency = OV.col("ctrlStrokeT") or 0 }, 0.2) end))

    local trackBtn = cn("TextButton", {
        Position = UDim2.fromOffset(182, 36), Size = UDim2.fromOffset(36, 22),
        ZIndex = 2, AutoButtonColor = false,
    }, panel)
    cc(trackBtn, 7); rg(trackBtn, "BackgroundColor3", "accent"); trackBtn.BackgroundTransparency = 0.12
    local tbl = cn("TextLabel", { BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Text="Track", TextSize=10, ZIndex=3 }, trackBtn)
    tf(tbl, Enum.FontWeight.SemiBold); rg(tbl, "TextColor3", "accentInk")
    track(trackBtn.MouseEnter:Connect(function() ctx.tw(trackBtn, { BackgroundTransparency = 0 }, 0.12) end))
    track(trackBtn.MouseLeave:Connect(function() ctx.tw(trackBtn, { BackgroundTransparency = 0.12 }, 0.12) end))

    local clearBtn = cn("TextButton", {
        Position = UDim2.fromOffset(224, 36), Size = UDim2.fromOffset(28, 22),
        ZIndex = 2, AutoButtonColor = false,
    }, panel)
    cc(clearBtn, 7); rg(clearBtn, "BackgroundColor3", "ctrl"); clearBtn.BackgroundTransparency = 0
    local cbl = cn("TextLabel", { BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Text="✕", TextSize=12, ZIndex=3 }, clearBtn)
    tf(cbl); rg(cbl, "TextColor3", "sub")
    track(clearBtn.MouseEnter:Connect(function() ctx.tw(clearBtn, { BackgroundTransparency = 0.5 }, 0.1) end))
    track(clearBtn.MouseLeave:Connect(function() ctx.tw(clearBtn, { BackgroundTransparency = 0 }, 0.1) end))

    local statusLbl = OV.lbl(panel, 10, "sub", nil, {
        Position = UDim2.fromOffset(10, 68),
        Text = "Target: none",
        Size = UDim2.new(1, -20, 0, 18),
        AutomaticSize = Enum.AutomaticSize.None,
        TextXAlignment = Enum.TextXAlignment.Left,
    })

    local avTarget = nil

    local function refreshStatus()
        if avTarget then
            statusLbl.Text = "Target: " .. avTarget
            statusLbl.TextColor3 = OV.col("purple")
        else
            statusLbl.Text = "Target: none"
            statusLbl.TextColor3 = OV.col("sub")
        end
    end

    track(trackBtn.MouseButton1Click:Connect(function()
        local nick = nickBox.Text:match("^%s*(.-)%s*$")
        if nick == "" then return end
        local found = findPlayerByName(nick)
        if found then
            avTarget = found.Name; refreshStatus()
        else
            statusLbl.Text = "не найден: " .. nick
            statusLbl.TextColor3 = OV.col("warn") or Color3.fromRGB(255,205,110)
        end
    end))

    track(clearBtn.MouseButton1Click:Connect(function()
        avTarget = nil; refreshStatus()
    end))

    track(RunService.Heartbeat:Connect(function()
        if __ZHD_DEAD[1] then return end
        panel.Visible = avEnabled()
        OV.at(avDragW, 40, 220)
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
        if __ZHD_DEAD[1] then return end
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
        -- avPanel is in OV.gui, destroyed by EXORA.Unload automatically
    end })

    -- ── Triggerbot ────────────────────────────────────────────────────────────
    local TB = "Aim/TB/"
    local function tbEnabled()    return Values[TB .. "Triggerbot Enabled"] end
    local function tbHotkeyEn()   return Values[TB .. "Hotkey Enable"] end
    local function tbDelay()      return (Values[TB .. "Delay (ms)"] or 100) / 1000 end
    local function tbKoCheck()    return Values[TB .. "KO Check"] end
    local function tbMeleeCheck() return Values[TB .. "Melee Check"] end
    local function tbFFCheck()    return Values[TB .. "ForceField Check"] ~= false end
    local function tbWallChk()    return Values[TB .. "Wall Check"] end
    local function tbMaxDist()    return Values[TB .. "Max Distance"] or 500 end
    local function tbMode()       return Values[TB .. "Trigger Mode"] or "Toggle" end
    local function tbToolChk()    return Values[TB .. "Tool Check"] end
    local function tbAllowedWpn() return Values[TB .. "Allowed Weapon"] or "Any" end
    local function tbMagnetic()      return Values[TB .. "Magnetic FOV"] end
    local function tbMagRadius()     return Values[TB .. "Magnetic Radius"] or 100 end
    local function tbKillTrack()     return Values[TB .. "Kill Tracking"] end
    local function tbPriorityOnly()  return Values[TB .. "Priority Only"] end
    local function tbShowList()      return Values[TB .. "Show Kill List"] end

    local tbLastFire = 0
    local tbKeyHeld  = false
    local tbKillList = {} -- {[playerName] = true}

    -- magnetic FOV circle
    local tbFovCircle
    pcall(function()
        tbFovCircle             = Drawing.new("Circle")
        tbFovCircle.Visible     = false
        tbFovCircle.Thickness   = 2
        tbFovCircle.NumSides    = 48
        tbFovCircle.Color       = Color3.fromRGB(255, 255, 255)
        tbFovCircle.Filled      = false
        tbFovCircle.Transparency = 0.35
    end)
    track(RunService.RenderStepped:Connect(function()
        if __ZHD_DEAD[1] then return end
        if not tbFovCircle then return end
        if tbEnabled() and tbMagnetic() then
            tbFovCircle.Position = UserInputService:GetMouseLocation()
            tbFovCircle.Radius   = tbMagRadius()
            tbFovCircle.Visible  = true
        else
            tbFovCircle.Visible = false
        end
    end))

    -- ── Kill List panel — EXORA-styled glass panel inside EXORA_OV ───────────

    local klPanel = OV.glass("Frame", {
        Size = UDim2.fromOffset(240, 300),
        AnchorPoint = Vector2.new(0, 0),
        Active = true, ClipsDescendants = true, Visible = false,
    }, OV.gui, 10)

    local klBar = cn("Frame", { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1 }, klPanel)
    OV.lbl(klBar, 10, "purple", Enum.FontWeight.Bold, {
        Text = "KILL LIST",
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -38, 1, 0),
        AutomaticSize = Enum.AutomaticSize.None,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local klGrip = OV.gripBtn(klPanel)
    klGrip.Position = UDim2.new(1, -26, 0, 4)
    local klDragW = OV.drag(klPanel, klBar, "Kill List", klGrip, {
        zones = {"right", "left", "bottom_right", "bottom_left"}
    })

    local klInput = cn("TextBox", {
        Position = UDim2.fromOffset(10, 36), Size = UDim2.fromOffset(170, 22),
        Text = "", PlaceholderText = "ник игрока...",
        TextSize = 11, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
    }, klPanel)
    cc(klInput, 7)
    rg(klInput, "BackgroundColor3", "ctrl"); rg(klInput, "BackgroundTransparency", "ctrlT")
    rg(klInput, "TextColor3", "text"); rg(klInput, "PlaceholderColor3", "sub"); tf(klInput)
    cn("UIPadding", { PaddingLeft = UDim.new(0, 8) }, klInput)
    local klInputStroke = cn("UIStroke", { Thickness = 1 }, klInput)
    rg(klInputStroke, "Color", "ctrlStroke"); rg(klInputStroke, "Transparency", "ctrlStrokeT")
    track(klInput.Focused:Connect(function() ctx.tw(klInputStroke, { Color = OV.col("purple"), Transparency = 0.15 }, 0.15) end))
    track(klInput.FocusLost:Connect(function() ctx.tw(klInputStroke, { Color = OV.col("ctrlStroke"), Transparency = OV.col("ctrlStrokeT") or 0 }, 0.2) end))

    local klAdd = cn("TextButton", {
        Position = UDim2.fromOffset(188, 36), Size = UDim2.fromOffset(42, 22),
        ZIndex = 2, AutoButtonColor = false,
    }, klPanel)
    cc(klAdd, 7); rg(klAdd, "BackgroundColor3", "accent"); klAdd.BackgroundTransparency = 0.12
    local klAddLbl = cn("TextLabel", { BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Text="+", TextSize=16, ZIndex=3 }, klAdd)
    tf(klAddLbl, Enum.FontWeight.SemiBold); rg(klAddLbl, "TextColor3", "accentInk")
    track(klAdd.MouseEnter:Connect(function() ctx.tw(klAdd, { BackgroundTransparency = 0 }, 0.1) end))
    track(klAdd.MouseLeave:Connect(function() ctx.tw(klAdd, { BackgroundTransparency = 0.12 }, 0.1) end))

    do local d = cn("Frame", { Position=UDim2.fromOffset(8,66), Size=UDim2.new(1,-16,0,1) }, klPanel)
       rg(d, "BackgroundColor3", "divider"); rg(d, "BackgroundTransparency", "dividerT") end

    local klScroll = cn("ScrollingFrame", {
        Position = UDim2.fromOffset(6, 72),
        Size = UDim2.new(1, -12, 1, -104),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ZIndex = 2,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, klPanel)
    rg(klScroll, "ScrollBarImageColor3", "sub")
    cn("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, klScroll)

    local klCount = OV.lbl(klPanel, 10, "sub", nil, {
        Position = UDim2.new(0, 10, 1, -26),
        Text = "0 в списке",
        Size = UDim2.new(1, -80, 0, 18),
        AutomaticSize = Enum.AutomaticSize.None,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local klClear = cn("TextButton", {
        AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -6),
        Size = UDim2.fromOffset(66, 20), ZIndex = 2, AutoButtonColor = false,
    }, klPanel)
    cc(klClear, 6); rg(klClear, "BackgroundColor3", "ctrl"); klClear.BackgroundTransparency = 0
    local klClearLbl = cn("TextLabel", { BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Text="Clear All", TextSize=10, ZIndex=3 }, klClear)
    tf(klClearLbl); rg(klClearLbl, "TextColor3", "sub")
    track(klClear.MouseEnter:Connect(function() ctx.tw(klClear, { BackgroundTransparency = 0.5 }, 0.1) end))
    track(klClear.MouseLeave:Connect(function() ctx.tw(klClear, { BackgroundTransparency = 0 }, 0.1) end))

    local function klRefresh()
        for _, c in ipairs(klScroll:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        local n = 0
        for pName in pairs(tbKillList) do
            n += 1
            local row = cn("Frame", { Size=UDim2.new(1,-4,0,26), LayoutOrder=n, ZIndex=3 }, klScroll)
            cc(row, 7); rg(row, "BackgroundColor3", "row"); rg(row, "BackgroundTransparency", "rowT")
            local nm = cn("TextLabel", { BackgroundTransparency=1, Position=UDim2.fromOffset(8,0),
                Size=UDim2.new(1,-36,1,0), TextSize=10, ZIndex=4,
                TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd }, row)
            tf(nm); nm.Text = pName; rg(nm, "TextColor3", "purple")
            local xBtn = cn("TextButton", {
                AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-4,0.5,0),
                Size=UDim2.fromOffset(24,20), ZIndex=4, AutoButtonColor=false, Text="×", TextSize=14,
            }, row)
            cc(xBtn, 5); rg(xBtn, "BackgroundColor3", "ctrl"); xBtn.BackgroundTransparency = 0
            rg(xBtn, "TextColor3", "sub")
            local captured = pName
            track(xBtn.MouseButton1Click:Connect(function() tbKillList[captured]=nil; klRefresh() end))
        end
        klCount.Text = n .. " в списке"
    end

    local function klAdd2(name)
        name = name:match("^%s*(.-)%s*$")
        if name == "" then return end
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Name:lower() == name:lower() or p.DisplayName:lower() == name:lower() then
                name = p.Name; break
            end
        end
        tbKillList[name] = true; klRefresh()
    end

    track(klAdd.MouseButton1Click:Connect(function() klAdd2(klInput.Text); klInput.Text="" end))
    track(klClear.MouseButton1Click:Connect(function()
        for k in pairs(tbKillList) do tbKillList[k] = nil end
        klRefresh()
    end))

    -- auto-add killer: ZHD doesn't fire CharacterAdded on death,
    -- HP just drops to ~0 then restores to full. Detect death via HP<3,
    -- save nearest enemy, add when HP restores back to full.
    local tbLastHp       = 100
    local tbDead         = false
    local tbKillerSnap   = nil -- Player instance

    track(RunService.Heartbeat:Connect(function()
        if __ZHD_DEAD[1] then return end
        if not tbKillTrack() then return end
        local char = lp.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        local hp = hum.Health

        if not tbDead and hp < 3 and tbLastHp > 10 then
            -- just died — grab nearest enemy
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
            -- respawned (health restored)
            tbDead = false
            if tbKillerSnap then
                tbKillList[tbKillerSnap.Name] = true
                klRefresh()
                tbKillerSnap = nil
            end
        end

        tbLastHp = hp
    end))

    track(RunService.Heartbeat:Connect(function()
        if __ZHD_DEAD[1] then return end
        klPanel.Visible = tbShowList()
        OV.at(klDragW, 320, 220)
    end))

    local function tbGetTarget()
        local t = mouse2.Target
        if not t then return nil end
        local char = t:FindFirstAncestorOfClass("Model")
        if not char then return nil end
        local p = Players:GetPlayerFromCharacter(char)
        if not p or p == lp then return nil end
        if tbPriorityOnly() then
            if next(tbKillList) == nil then return nil end
            if not tbKillList[p.Name] then return nil end
        end
        if tbFFCheck() and char:FindFirstChildOfClass("ForceField") then return nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if tbKoCheck() and hum then
            if hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then return nil end
        end
        -- also check BodyEffects K.O BoolValue (ZHD-specific)
        local be = char:FindFirstChild("BodyEffects")
        if tbKoCheck() and be then
            local ko = be:FindFirstChild("K.O") or be:FindFirstChild("KO")
            if ko and ko.Value then return nil end
        end
        if not isAlive(char) then return nil end
        local lc = lp.Character
        if lc then
            local myRoot = lc:FindFirstChild("HumanoidRootPart")
            local tRoot  = char:FindFirstChild("HumanoidRootPart")
            if myRoot and tRoot and (myRoot.Position - tRoot.Position).Magnitude > tbMaxDist() then return nil end
        end
        if tbWallChk() then
            local origin = workspace.CurrentCamera.CFrame.Position
            local dir    = t.Position - origin
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = lc and {lc} or {}
            params.IgnoreWater = true
            local hit = workspace:Raycast(origin, dir, params)
            if hit and not hit.Instance:IsDescendantOf(char) then return nil end
        end
        return p
    end

    local function tbGetTool()
        local char = lp.Character
        if not char then return nil end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if not tool then return nil end
        local n = tool.Name:lower()
        -- melee/food check
        if tbMeleeCheck() then
            for _, kw in ipairs(MELEE_FOOD) do
                if n:find(kw, 1, true) then return nil end
            end
        end
        -- tool whitelist (dropdown)
        if tbToolChk() then
            local wpn = tbAllowedWpn()
            if wpn ~= "Any" then
                local ok = (wpn == "Revolver"     and n:find("revolver", 1, true)) or
                           (wpn == "Double Barrel" and (n:find("double", 1, true) or n:find("barrel", 1, true))) or
                           (wpn == "Tactical"      and (n:find("tactical", 1, true) or n:find("tact", 1, true)))
                if not ok then return nil end
            end
        end
        return tool
    end

    track(RunService.Heartbeat:Connect(function()
        if __ZHD_DEAD[1] then return end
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
            if tbEnabled() and tbGetTarget() then
                tool:Activate()
            end
        end)
    end))

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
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
        local tbkCode = keyOf(Values[TB .. "Triggerbot Key"] or "Z")
        if tbkCode and inp.KeyCode == tbkCode then tbKeyHeld = false end
    end))
    track({ Disconnect = function()
        if tbFovCircle then pcall(function() tbFovCircle:Remove() end) end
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
    EXORA.Start(L, { id = "zhd", pages = PAGES, features = features,
        defaults = { ["Overlay/Pos/AimViewer"] = "", ["Overlay/Pos/Kill List"] = "" }
    })
end


