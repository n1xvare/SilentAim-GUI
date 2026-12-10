local ENV = (getgenv and getgenv()) or _G
if ENV.EXORA and ENV.EXORA.Unload then pcall(ENV.EXORA.Unload) end
if ENV.__DES_DEAD then ENV.__DES_DEAD[1] = true end
local __DES_DEAD = {false}
ENV.__DES_DEAD = __DES_DEAD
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
            T("Damage Boost", false),
        }, right = {
            S("Extra Shots", 5, 1, 20, "x"),
            S("Damage Mult", 2, 2, 10, "x"),
        }},
        { name = "AimViewer", id = "AV", left = {
            T("AimViewer Enabled", true),
            K("AimViewer Key", "RightControl"),
            { t = "input", l = "Watch Target", ph = "player name..." },
        }, right = {} },
        { name = "Triggerbot", id = "TB", left = {
            T("Triggerbot Enabled", false),
            T("Hotkey Enable",       false),
            T("ForceField Check",    true),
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
    local function extraShots(handle)
        local base = Values[DM .. "Extra Shots"] or 5
        if handle then
            local tool = pcall(function() return handle.Parent end) and handle.Parent
            local name = (tool and tool.Name) or ""
            if name:find("Double%-Barrel") or name:find("DB ") or name:find("DB]") then
                return math.min(base, 1)   -- DB mag = 2
            elseif name:find("Tactical") or name:find("Revolver") or name:find("Deagle") or name:find("Pistol") then
                return math.min(base, 5)   -- these mag = 6
            end
        end
        return base
    end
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
                    table.insert(ptCache, { part = part, off = CFrame.new(sz.X * f.X, sz.Y * f.Y, sz.Z * f.Z) })
                end
            end
        end
        return ptCache
    end

    -- The N sample points closest to the click (instead of the single closest one): that is what the pellets of a shot are
    -- spread over, so the volley lands as a pattern on the body around the click instead of a guaranteed hit on one point.
    local SPREAD_TAKE = 200        -- never look at more than ~200 points
    local SPREAD_PER_PART = 14     -- and never take more than this from one body part (so a volley covers the whole body)

    -- where the shot was fired on screen: under the cursor, or the screen centre with shift-lock / first person
    local function clickScreenPos()
        if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
            return Vector2.new(workspace.CurrentCamera.ViewportSize.X / 2, workspace.CurrentCamera.ViewportSize.Y / 2)
        end
        return UserInputService:GetMouseLocation()
    end

    local function nearestPoints(char, screenPos, n, perPartCap)
        local cam  = workspace.CurrentCamera
        local root = char:FindFirstChild("HumanoidRootPart")
        local vel  = root and root.AssemblyLinearVelocity or Vector3.zero
        local pred = prediction()
        local pts  = getPoints(char)
        local scored = {}
        for i = 1, math.min(#pts, SPREAD_TAKE) do
            local pt = pts[i]
            local wpos = (pt.part.CFrame * pt.off).Position + vel * pred
            local sc, on = cam:WorldToViewportPoint(wpos)
            if on and sc.Z > 0 then
                scored[#scored + 1] = { d = (Vector2.new(sc.X, sc.Y) - screenPos).Magnitude, pos = wpos, part = pt.part }
            end
        end
        table.sort(scored, function(a, b) return a.d < b.d end)
        local out, perPart = {}, {}
        for _, e in ipairs(scored) do
            local key = e.part
            local c = perPart[key] or 0
            if c < (perPartCap or SPREAD_PER_PART) then
                perPart[key] = c + 1
                out[#out + 1] = e
                if #out >= (n or 200) then break end
            end
        end
        return out
    end

    local function getClosestPoint(char, screenPos)
        local best = nearestPoints(char, screenPos, 1)[1]
        if best then return best.pos, best.part end
        return nil
    end

    -- в”Ђв”Ђ targeting state в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

    local target_pos  = Vector3.zero
    local target_part = nil
    local target_char = nil
    local targeting   = false
    -- The end point of a shot is queued by whoever redirects it (the __namecall hook for the ShootGun method, the Tool.Activated
    -- handler for MousePos), so there is deliberately no separate "shot fired" trigger: two triggers for one shot would give it two
    -- queue entries and push the beams of the shot after it.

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
            -- Both modes take the sample point nearest to the click (the head used to be taken blindly, which is what made every
            -- shot a guaranteed head hit). Scatter only decides how the pellets are spread in the __namecall hook.
            local pos, part = getClosestPoint(char, clickScreenPos())
            if pos then
                target_pos = pos; target_part = part; targeting = true
                if circle then circle.Color = Color3.fromRGB(255, 70, 70) end
                return
            end
        end
        targeting = false; target_char = nil; target_pos = Vector3.zero; target_part = nil
        if circle then circle.Color = fovColor() end
    end))

    -- ── the local bullet visual: the beam you see must end where the shot went ─────
    -- Runs for EVERY redirected shot (both SA methods) — the game draws the local beam from the cursor ray, so without this the
    -- bullet visibly flies past the player you damaged while everyone else sees it land on him.

    -- One queue entry per shot, not per pellet: { pos = where this bullet really went, t = when it was fired }.
    -- The aim changes on the very next frame (target dies, moves, you flick), so the END point is frozen here at shot time.
    local pendingBeams = {}
    local MAX_PENDING = 64

    local function pushBeam(pos, when_, group)
        if typeof(pos) ~= "Vector3" or pos == Vector3.zero then return end
        if #pendingBeams >= MAX_PENDING then table.remove(pendingBeams, 1) end
        local g = nil
        if type(group) == "table" then
            g = {}
            for i, v in ipairs(group) do if typeof(v) == "Vector3" then g[i] = v end end
            if #g == 0 then g = nil elseif #g > 1 then table.sort(g, function(a, b) return (a - pos).Magnitude < (b - pos).Magnitude end) end
        end
        pendingBeams[#pendingBeams + 1] = { pos = pos, t = when_ or os.clock(), group = g, n = 0 }
    end

    -- take the end point for the next beam (the oldest shot still young enough); nil = nothing is waiting, leave the beam alone
    local function takeBeam(maxAge)
        local now = os.clock()
        while #pendingBeams > 0 and now - pendingBeams[1].t > maxAge do table.remove(pendingBeams, 1) end
        local e = pendingBeams[1]
        if not e then return nil end
        if e.group then
            -- a volley: hand out its per-pellet points one by one (already ordered from the centre outwards)
            e.n = e.n + 1
            if e.n >= #e.group then table.remove(pendingBeams, 1) end
            return e.group[e.n]
        end
        table.remove(pendingBeams, 1)
        return e.pos
    end

    -- drop shots nobody asked about (a volley that produced fewer beams than pellets must not leak into the next shot)
    task.spawn(function()
        while true do
            task.wait(1)
            local now = os.clock()
            while #pendingBeams > 0 and now - pendingBeams[1].t > 1.5 do table.remove(pendingBeams, 1) end
        end
    end)

    -- push one shot: pos = where it ended (MousePos mode), or pos + a list of per-pellet end points (spread volley)
    local function pushShot(pos, group)
        pushBeam(pos or target_pos, os.clock(), group)
    end

    -- Rapid fire repeats the same volley: every repeat gets its own queue entry, otherwise its beams would be drawn towards the
    -- points of the previous volley (that was one of the "beams land somewhere random" cases).
    local function extraVolleys(self, args)
        local n = extraShots and extraShots(args[2]) or 0
        local last = pendingBeams[#pendingBeams]
        -- only reuse a point from THIS shot (an old queued entry belongs to a previous one)
        if not (last and os.clock() - last.t < 0.3) then last = nil end
        local base = last and (last.group or { last.pos })
        for _ = 1, n do
            if base then pushShot(last.pos, base) end
            old_nc(self, table.unpack(args, 1, args.n))
        end
    end

    -- Re-point a beam's own end attachment so the LOCAL beam ends on the target too (works with or without a pending entry).
    local function redirectBeam(beam, pos)
        if not (beam and beam.Parent and typeof(pos) == "Vector3" and pos ~= Vector3.zero) then return end
        local a0, a1 = beam.Attachment0, beam.Attachment1
        if not (a0 and a1) then return end
        -- our own beams are drawn from real hit points already
        if a0.WorldPosition and (a0.WorldPosition - pos).Magnitude < 2 then return end
        beam:SetAttribute("EXORA_AIM", true)
        -- the game may rebuild Attachment1 right after the shot: hold it for a few frames (cheap, no permanent loop)
        for i = 0, 5 do
            task.delay(i * 0.04, function()
                if not beam.Parent then return end
                local a = beam.Attachment1
                if a and a ~= a1 then a1 = a end
                if a1 and a1.Parent then a1.WorldPosition = pos end
            end)
        end
    end

    -- в”Ђв”Ђ mouse remote + gun hook в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

    -- ── beam watcher: hook every container the game spawns bullets in ─────────────
    -- (straight into workspace.Ignored, or inside a folder — and the container may not exist yet when the script starts)
    do
        local hooked = setmetatable({}, { __mode = "k" })
        local watch
        local function onBeam(beam)
            if not beam.Parent then return end
            local a0, a1 = beam.Attachment0, beam.Attachment1
            if not (a0 and a1) then return end
            -- Only OUR bullets: a beam that starts next to another player must never be touched (that would look like a cheat to him).
            local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            local muzzle = a0.WorldPosition
            if not (root and muzzle) or (muzzle - root.Position).Magnitude > 30 then return end
            -- one queue entry per SHOT: the pellets of one shot share it, so a beam without a waiting entry changes nothing
            local pos = takeBeam(1.0)
            if not pos then return end
            -- the game's own beam: put its end where the bullet really went. Its partners get exactly this, so it cannot desync anyone.
            redirectBeam(beam, pos)
        end
        -- only containers worth looking into: a folder / model, or the BULLET_RAYS part itself (never every debris part in Ignored —
        -- that would mean one connection per effect object)
        local function worth(c)
            return c:IsA("Folder") or c:IsA("Model") or c.Name:find("BULLET_RAYS", 1, true) ~= nil
        end
        watch = function(container)
            if not (container and container.ChildAdded) or hooked[container] then return end
            hooked[container] = true
            for _, c in ipairs(container:GetChildren()) do
                if c:IsA("Beam") then task.defer(onBeam, c) elseif worth(c) then watch(c) end
            end
            track(container.ChildAdded:Connect(function(c)
                if c:IsA("Beam") then task.defer(onBeam, c) elseif worth(c) then watch(c) end
            end))
            track(container.DescendantAdded:Connect(function(d)
                if d:IsA("Beam") and d.Parent and d.Parent.Name:find("BULLET_RAYS", 1, true) then task.defer(onBeam, d) end
            end))
        end
        local ign = workspace:FindFirstChild("Ignored")
        if ign then watch(ign) else
            track(workspace.ChildAdded:Connect(function(c) if c.Name == "Ignored" then watch(c) end end))
        end
    end

    local mouse_remote = nil
    local mouse_arg    = nil
    local gun_conn     = nil

    local function connectGun(tool)
        if gun_conn then gun_conn:Disconnect(); gun_conn = nil end
        gun_conn = tool.Activated:Connect(function()
            if enabled() and targeting and mouse_remote and saMethod() == "MousePos" then
                -- the local beam is drawn from the cursor either way, so tell the watcher where this shot really ends
                pushShot(target_pos)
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

            -- redirect one pellet to ITS OWN point (pPos) on its own body part (pPart) — that is what makes the shot a spread
            -- instead of every pellet landing on one guaranteed point. Handles plain tables AND read-only RaycastResult userdata.
            local function redirectPellet(arr, i, pPos, pPart)
                pPos  = pPos or target_pos
                pPart = pPart or target_part
                local b = arr[i]
                local t
                if type(b) == "table" then
                    t = b
                elseif typeof(b) == "RaycastResult" then
                    -- RaycastResult is read-only; swap with a proxy plain table
                    t = { Distance = b.Distance, Material = b.Material }
                    arr[i] = t
                end
                if t then
                    local pDir = (pPos - origin).Unit
                    t.Result1    = pPos;   t.Result2  = pPart;  t.Result3   = -pDir
                    t.Position   = pPos;   t.Instance = pPart;  t.Normal    = -pDir
                    t.HitPos     = pPos;   t.HitPart  = pPart;  t.HitNormal = -pDir
                    t.AimPosition = pPos
                end
            end

            -- the points the pellets of THIS shot are spread over: the nearest body sample points to the click, on the target.
            -- (no "one guaranteed pellet": every pellet gets its own point)
            local CLUSTER_RADIUS = 48   -- px: how tight "Cluster Pellets" keeps the bunch around the click

            local function spreadPoints(n)
                local click = clickScreenPos()
                n = math.max(n, 1)
                -- "Scatter (200 pts)" ON  = the volley covers the whole body (max N points per part)
                -- "Scatter (200 pts)" OFF = nearest N points regardless of the part
                local pts = nearestPoints(target_char, click, n, scatter() and SPREAD_PER_PART or SPREAD_TAKE)
                if cluster() then
                    -- "Cluster Pellets" ON = keep only the points close to the click, i.e. a tight bunch (still several points)
                    local cam, near = workspace.CurrentCamera, {}
                    for _, e in ipairs(pts) do
                        local sc, on = cam:WorldToViewportPoint(e.pos)
                        if on and (Vector2.new(sc.X, sc.Y) - click).Magnitude <= CLUSTER_RADIUS then near[#near + 1] = e end
                    end
                    if #near > 0 then pts = near end
                end
                if #pts == 0 then return nil end
                return pts
            end

            -- path 1: args[4] is the pellet array (double barrel uses "backdoor", others use "ShootGun")
            if (isShootGun or isBackdoor) and type(args[4]) == "table" then
                local pts = spreadPoints(#args[4])
                local shotPoints = {}
                if pts then
                    -- every pellet goes to its OWN nearest point around the click (the pellets share the N nearest points when
                    -- there are more pellets than points)
                    for i = 1, #args[4] do
                        local p = pts[(i - 1) % #pts + 1]
                        redirectPellet(args[4], i, p.pos, p.part)
                        shotPoints[#shotPoints + 1] = p.pos
                    end
                else
                    for i in ipairs(args[4]) do
                        redirectPellet(args[4], i)
                        shotPoints[#shotPoints + 1] = target_pos
                    end
                end
                pushShot(target_pos, shotPoints)
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    extraVolleys(self, args)
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            -- path 1b: args[4] is AimPos (Vector3) and args[5] is the pellet array
            if isShootGun and typeof(args[4]) == "Vector3" and type(args[5]) == "table" then
                args[4] = target_pos
                local pts = spreadPoints(#args[5])
                local shotPoints = {}
                if pts then
                    for i = 1, #args[5] do
                        local p = pts[(i - 1) % #pts + 1]
                        redirectPellet(args[5], i, p.pos, p.part)
                        shotPoints[#shotPoints + 1] = p.pos
                    end
                else
                    for i in ipairs(args[5]) do
                        redirectPellet(args[5], i)
                        shotPoints[#shotPoints + 1] = target_pos
                    end
                end
                pushShot(target_pos, shotPoints)
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    extraVolleys(self, args)
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            -- path 2: single-bullet guns (revolver, tactical, etc.)
            if isShootGun and typeof(args[5]) == "Vector3" then
                -- a single-bullet gun has nothing to spread: it takes the nearest point to the click (see getClosestPoint)
                args[5] = target_pos; args[6] = target_part; args[7] = -dir
                pushShot(target_pos)
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    extraVolleys(self, args)
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            if isBackdoor and typeof(args[5]) == "Vector3" then
                args[5] = target_pos; args[6] = target_part; args[7] = -dir
                pushShot(target_pos)
                local mult = dmgMult()
                if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
                if rapidfire() then
                    extraVolleys(self, args)
                end
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            -- debug: logs arg layout for any ShootGun that slipped all paths
            if isShootGun then
                local dbg = {}
                for i = 1, args.n do dbg[i] = string.format("[%d]%s", i, typeof(args[i])) end
                warn("[SA] unmatched layout:", table.concat(dbg, " "))
            end
        end
        if (isShootGun or isBackdoor) then
            local mult = dmgMult()
            if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
            if rapidfire() then
                extraVolleys(self, args)
                return old_nc(self, table.unpack(args, 1, args.n))
            end
            if mult > 1 then
                return old_nc(self, table.unpack(args, 1, args.n))
            end
        end
        return old_nc(self, ...)
    end)
    setreadonly(mt, true)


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
    local function tbFFCheck()       return Values[TB .. "ForceField Check"] ~= false end
    local function tbMaxDist()       return Values[TB .. "Max Distance"] or 500 end
    local function tbMode()          return Values[TB .. "Trigger Mode"] or "Toggle" end
    local function tbAllowedWpn()    return Values[TB .. "Allowed Weapon"] or "Any" end
    local function tbMagnetic()      return Values[TB .. "Magnetic FOV"] end
    local function tbMagRadius()     return Values[TB .. "Magnetic Radius"] or 100 end
    local function tbKillTrack()     return Values[TB .. "Kill Tracking"] end
    local function tbPriorityOnly()  return Values[TB .. "Priority Only"] end

    local tbLastFire = 0
    local tbKeyHeld  = false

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
        if __DES_DEAD[1] then return end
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
        if kochk() and isKOd(p) then return nil end
        local lc = lp.Character
        if lc then
            local myRoot = lc:FindFirstChild("HumanoidRootPart")
            local tRoot  = char:FindFirstChild("HumanoidRootPart")
            if myRoot and tRoot and (myRoot.Position - tRoot.Position).Magnitude > tbMaxDist() then return nil end
        end
        if wallchk() and wallBlocked(char) then return nil end
        if gunchk() and not lpHasGun() then return nil end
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
        if gunchk() then
            local n = tool.Name:lower()
            for _, kw in ipairs(MELEE_FOOD) do
                if n:find(kw, 1, true) then return nil end
            end
        end
        return tool
    end

    track(RunService.Heartbeat:Connect(function()
        if __DES_DEAD[1] then return end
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
        if __DES_DEAD[1] then return end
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
        if __DES_DEAD[1] then return end
        local tbkCode = keyOf(Values[TB .. "Triggerbot Key"] or "Z")
        if tbkCode and inp.KeyCode == tbkCode then tbKeyHeld = false end
    end))

    -- kill tracking
    local tbLastHp     = 100
    local tbDead       = false
    local tbKillerSnap = nil

    track(RunService.Heartbeat:Connect(function()
        if __DES_DEAD[1] then return end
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

local LAST_UPDATE = "10.12.2025"

local L = EXORA.Loader.new({ title = "Des Hood", minTime = 2.5 })
local steps = {
    { "Checking executor", function()
        return "Executor: " .. table.concat({ identifyexecutor and identifyexecutor() or "unknown" }, " ")
    end, 0.5 },
    { "Last update: " .. LAST_UPDATE, nil, 0.4 },
    { "Preparing interface...", nil, 0.3 },
}
if L:Run(steps, 0, 28) then
    EXORA.Start(L, { id = "deshood", pages = PAGES, features = features })
end
