local ENV = (getgenv and getgenv()) or _G
if ENV.EXORA and ENV.EXORA.Unload then pcall(ENV.EXORA.Unload) end
if ENV.__DES_DEAD then ENV.__DES_DEAD[1] = true end
local __DES_DEAD = {false}
ENV.__DES_DEAD = __DES_DEAD
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()
local T, S, K, D, B, KM = EXORA.T, EXORA.S, EXORA.K, EXORA.D, EXORA.B, EXORA.KM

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
            T("Limit Target FOV",    false),
            T("Pause While Typing",  true),
            T("Single Shot per Target", false),
            T("Use Silent Aim Target", false),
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
            S("Target FOV Radius", 100, 10, 600, " px"),
            S("Shot Interval (ms)", 100, 30, 2000, "ms"),
            D("Hit Region", "Any", { "Any", "Head", "Torso" }),
        }},
        { name = "Triple Shot", id = "TR", left = {
            T("Triple Shot Enabled", false),
        }, right = {
            KM("Triple Shot Key", "V", "Triple Shot Mode", {"Always", "Toggle", "Hold"}, "Always"),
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
    local GuiService       = game:GetService("GuiService")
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
            local sc, on = cam:WorldToScreenPoint(wpos)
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
    local just_fired     = false
    local snapshot_pos  = Vector3.zero
    local snapshot_fwd  = Vector3.zAxis
    local function fireShot()
        if target_pos == Vector3.zero then
            just_fired = false; snapshot_pos = Vector3.zero
            return
        end
        snapshot_pos = target_pos
        snapshot_fwd = workspace.CurrentCamera.CFrame.LookVector
        just_fired   = true
        task.delay(0.5, function() just_fired = false; snapshot_pos = Vector3.zero end)
    end
    local function hookAmmo(ammoVal)
        local prev = ammoVal.Value
        ammoVal.Changed:Connect(function(v)
            if v < prev then fireShot() end
            prev = v
        end)
    end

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
                local sc, on = cam:WorldToScreenPoint(part.Position)
                if not on then continue end
                local d = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
                if d < fov() and d < bd then
                    -- also check on-screen (Z>0)
                    if sc.Z > 0 then best = p; bd = d end
                end
            else
                -- proximity to local player (world-space) — still must be within FOV on screen
                local sc, on = cam:WorldToScreenPoint(part.Position)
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
            if scatter() then
                local inset = GuiService:GetGuiInset()
                local sp = proximity() and mousePos
                    or Vector2.new(cam.ViewportSize.X/2 + inset.X, cam.ViewportSize.Y/2 + inset.Y)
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
        targeting = false; target_char = nil; target_pos = Vector3.zero; target_part = nil
        if circle then circle.Color = fovColor() end
    end))

    -- в”Ђв”Ђ beam redirect (cluster mode only) в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђ

    -- Match local visual rays to redirected results in either creation order.
    -- No global FIFO: another player's ray cannot consume a local pellet.
    local visualShots, visualBeams = {}, {}
    local VISUAL_TTL, VISUAL_LIMIT = 0.4, 128
    local visualStopped = false
    local visualLastWarning = -math.huge

    local function releaseVisualBeam(candidate)
        if candidate.hidden then
            pcall(function() candidate.beam.Enabled = candidate.wasEnabled end)
            candidate.hidden = false
        end
    end

    local function clearVisualShots()
        for _, candidate in ipairs(visualBeams) do releaseVisualBeam(candidate) end
        table.clear(visualShots)
        table.clear(visualBeams)
    end

    local function resultPosition(result)
        if typeof(result) == "Vector3" then return result end
        if typeof(result) == "RaycastResult" then return result.Position end
        if type(result) ~= "table" then return nil end
        for _, key in ipairs({"Result1", "Position", "HitPos", "AimPosition"}) do
            if typeof(result[key]) == "Vector3" then return result[key] end
        end
        return nil
    end

    local function ownRay(beam)
        local char = lp.Character
        local ray = beam.Parent
        while ray and ray ~= workspace do
            if ray.Name:find("BULLET_RAYS", 1, true) then
                -- OwnerCharacter is set by GunHandler before parenting the ray.
                if char and ray:GetAttribute("OwnerCharacter") == char.Name then
                    return ray
                end
                return nil
            end
            ray = ray.Parent
        end
        return nil
    end

    local function syncVisualShots()
        if visualStopped or __DES_DEAD[1] then return end
        if not enabled() or saMethod() ~= "ShootGun" then
            clearVisualShots()
            return
        end
        local now = os.clock()
        for i = #visualShots, 1, -1 do
            local shot = visualShots[i]
            if now - shot.time > VISUAL_TTL then
                table.remove(visualShots, i)
            elseif not shot.originResolved then
                shot.originResolved = true
                -- Instance methods must run outside the FireServer namecall hook.
                -- Nested namecalls can replace the method used by old_nc.
                local ok, origin = pcall(function()
                    local handle = shot.handle
                    if typeof(handle) ~= "Instance" or not handle:IsA("BasePart") then return nil end
                    local muzzle = handle:FindFirstChild("Muzzle")
                    return muzzle and muzzle:IsA("Attachment") and muzzle.WorldPosition or handle.Position
                end)
                if ok then shot.origin = origin end
                shot.handle = nil
            end
        end
        for i = #visualBeams, 1, -1 do
            local candidate = visualBeams[i]
            local beam = candidate.beam
            if not beam.Parent or now - candidate.time > VISUAL_TTL then
                releaseVisualBeam(candidate)
                table.remove(visualBeams, i)
                continue
            end
            -- Keep pending local effects hidden until their endpoint is corrected.
            -- The render callback also protects against later game-side enabling.
            if candidate.hidden then beam.Enabled = false end
            local ray = ownRay(beam)
            local a0, a1 = beam.Attachment0, beam.Attachment1
            if not (ray and a0 and a1) then continue end
            local bestIndex, bestError = nil, math.huge
            for j, shot in ipairs(visualShots) do
                local endpointError = (a1.WorldPosition - shot.from).Magnitude
                local originMatches = not shot.origin
                    or (a0.WorldPosition - shot.origin).Magnitude <= 6
                if originMatches and endpointError <= 0.5 and endpointError < bestError then
                    bestIndex, bestError = j, endpointError
                end
            end
            if bestIndex then
                local shot = visualShots[bestIndex]
                -- Parent to the ray so the endpoint shares its full lifetime.
                -- Do not move attachments shared by other effects.
                local endpoint = Instance.new("Attachment")
                endpoint.Name = "EXORA_VisualEndpoint"
                endpoint.Parent = ray
                endpoint.WorldPosition = shot.to
                beam.Attachment1 = endpoint
                releaseVisualBeam(candidate)
                table.remove(visualShots, bestIndex)
                table.remove(visualBeams, i)
            end
        end
    end

    local function queueVisualShot(original, redirected, handle, origin)
        if visualStopped or __DES_DEAD[1] then return end
        local from = resultPosition(original)
        if not from or typeof(redirected) ~= "Vector3" then return end
        -- Only capture data here. Do not call Instance methods, render, or yield:
        -- this function runs before old_nc forwards the original FireServer.
        visualShots[#visualShots + 1] = {
            from = from, to = redirected, handle = handle, origin = origin,
            originResolved = typeof(origin) == "Vector3", time = os.clock(),
        }
        if #visualShots > VISUAL_LIMIT then table.remove(visualShots, 1) end
    end

    track(workspace.DescendantAdded:Connect(function(obj)
        if visualStopped or __DES_DEAD[1] or not enabled() or saMethod() ~= "ShootGun" then return end
        if not obj:IsA("Beam") or not ownRay(obj) then return end
        if not targeting and #visualShots == 0 then return end
        local candidate = {beam = obj, time = os.clock(), wasEnabled = obj.Enabled, hidden = true}
        visualBeams[#visualBeams + 1] = candidate
        obj.Enabled = false
        if #visualBeams > VISUAL_LIMIT then releaseVisualBeam(table.remove(visualBeams, 1)) end
        -- Never show the original endpoint while awaiting shot data/attachments.
    end))
    local function updateVisualShots()
        local ok, err = pcall(syncVisualShots)
        if not ok then
            clearVisualShots()
            if os.clock() - visualLastWarning > 5 then
                visualLastWarning = os.clock()
                warn("[EXORA] Visual sync skipped:", err)
            end
        end
    end
    track(RunService.Heartbeat:Connect(updateVisualShots))
    track(RunService.RenderStepped:Connect(updateVisualShots))
    track(lp.CharacterAdded:Connect(clearVisualShots))
    track({Disconnect = function()
        visualStopped = true
        clearVisualShots()
    end})


    local mouse_remote = nil
    local mouse_arg    = nil
    local gun_conn     = nil

    local function connectGun(tool)
        if gun_conn then gun_conn:Disconnect(); gun_conn = nil end
        gun_conn = tool.Activated:Connect(function()
            fireShot()
            if enabled() and targeting and mouse_remote and saMethod() == "MousePos" then
                mouse_remote:FireServer(mouse_arg, target_pos)
            end
        end)
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("NumberValue") and (d.Name == "ammo" or d.Name == "Ammo" or d.Name == "AMMO") then
                hookAmmo(d)
            end
        end
        tool.DescendantAdded:Connect(function(o)
            if o:IsA("NumberValue") and (o.Name == "ammo" or o.Name == "Ammo" or o.Name == "AMMO") then
                hookAmmo(o)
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

    -- Cache unbound engine methods BEFORE installing __namecall. Calling these
    -- with an explicit receiver avoids overwriting the active FireServer method.
    local shotIsA = game.IsA
    local shotFindChild = game.FindFirstChild
    local shotGetAttribute = game.GetAttribute
    local shotIsDescendant = game.IsDescendantOf
    local shotFindAncestor = game.FindFirstAncestorOfClass
    local shotFindClass = game.FindFirstChildOfClass
    local shotRaycast = workspace.Raycast
    local function shotgunOriginVariant()
        return game.PlaceId == 140035373308930 or game.GameId == 10787537586
    end

    local function weaponShotRange(tool)
        -- The connected Des Hood client stores this as tool.Range.Value.
        -- Older GunHandler versions used a tool attribute instead.
        local rangeValue = shotFindChild(tool, "Range")
        local range
        if rangeValue and (shotIsA(rangeValue, "NumberValue") or shotIsA(rangeValue, "IntValue")) then
            range = rangeValue.Value
        else
            range = shotGetAttribute(tool, "Range")
        end
        if type(range) ~= "number" or range ~= range or range <= 0 or range == math.huge then return nil end
        -- Verified in this place's GunHandler.Shoot: math.min(p31.Range, 200).
        local cap = game.PlaceId == 106336635595718 and 200 or 15000
        return math.min(range, cap)
    end

    local function shotPathBlocked(context, direction)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        local excluded = table.clone(context.params.FilterDescendantsInstances)
        params.FilterDescendantsInstances = excluded
        -- Match GunHandler.castThrough: invisible non-colliding helper parts
        -- are not walls; character parts and solid/visible geometry still block.
        for skipped = 0, 8 do
            local hit = shotRaycast(workspace, context.origin, direction, params)
            if not hit then return false end
            local part = hit.Instance
            if not part or not shotIsA(part, "BasePart") or part.CanCollide or part.Transparency < 0.95 then return true end
            local model = shotFindAncestor(part, "Model")
            if model and shotFindClass(model, "Humanoid") then return true end
            if skipped == 8 then return true end
            excluded[#excluded + 1] = part
            params.FilterDescendantsInstances = excluded
        end
        return true
    end

    local function shotContext(handle, character, part, reportedOrigin)
        local ok, context = pcall(function()
            local localChar = lp.Character
            if not localChar or not character or not character.Parent then return nil end
            if typeof(part) ~= "Instance" or not shotIsA(part, "BasePart") or not shotIsDescendant(part, character) then return nil end
            if typeof(handle) ~= "Instance" or not shotIsA(handle, "BasePart") then return nil end
            if not shotIsDescendant(handle, localChar) then return nil end
            local tool = handle.Parent
            if not tool or not shotIsA(tool, "Tool") then return nil end
            local range = weaponShotRange(tool)
            if not range then return nil end
            local muzzle = shotFindChild(handle, "Muzzle")
            local origin
            if shotgunOriginVariant()
                and typeof(reportedOrigin) == "Vector3"
                and (reportedOrigin - handle.Position).Magnitude <= 6 then
                -- GunClient sends the exact origin in argument 3. Its shotgun
                -- fallback is offset from Handle and ignores Handle.Muzzle.
                origin = reportedOrigin
            elseif shotgunOriginVariant() and tool.Name == "[Double-Barrel SG]" then
                origin = (handle.CFrame * CFrame.new(0, 0.35, -2.2)).Position
            elseif shotgunOriginVariant() and tool.Name == "[TacticalShotgun]" then
                origin = (handle.CFrame * CFrame.new(0, 0.25, -2.5)).Position
            elseif shotgunOriginVariant() and tool.Name == "[Revolver]" then
                origin = (handle.CFrame * CFrame.new(-1, 0.4, 0)).Position
            elseif muzzle and shotIsA(muzzle, "Attachment") then
                origin = muzzle.WorldPosition
            elseif not muzzle and tool.Name == "[TacticalShotgun]" then
                -- Some Des Hood copies omit the Tactical muzzle attachment.
                origin = handle.Position
            else
                return nil
            end
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            -- These rays test obstruction, not current-body intersection: the
            -- predicted point may be ahead of the target's current position.
            -- Excluding the target lets both finite segments reach their ends.
            local ignored = shotFindChild(workspace, "Ignored")
            params.FilterDescendantsInstances = ignored and {localChar, character, ignored} or {localChar, character}
            params.IgnoreWater = true
            return {origin = origin, range = math.min(range, 15000),
                part = part, actualPosition = part.Position, material = part.Material, params = params}
        end)
        return ok and context or nil
    end

    local function validatedTargetHit(context, aim)
        if not context or typeof(aim) ~= "Vector3" then return nil end
        local ok, result = pcall(function()
            local direction = aim - context.origin
            local distance = direction.Magnitude
            if distance ~= distance or distance < 0.0001 or distance > context.range then return nil end
            local actualDirection = context.actualPosition - context.origin
            local actualDistance = actualDirection.Magnitude
            if actualDistance ~= actualDistance or actualDistance < 0.0001 or actualDistance > context.range then return nil end
            -- Check the current target as well as the predicted endpoint, so
            -- prediction cannot move a hidden/out-of-range target into eligibility.
            if not context.actualChecked then
                context.actualBlocked = shotPathBlocked(context, actualDirection)
                context.actualChecked = true
            end
            if context.actualBlocked then return nil end
            if shotPathBlocked(context, direction) then return nil end
            return {Position = aim, Instance = context.part, Normal = -direction.Unit,
                Distance = distance, Material = context.material}
        end)
        return ok and result or nil
    end

    local function physicalPellet(original, hit)
        local pellet = type(original) == "table" and table.clone(original) or {}
        pellet.Result1 = hit.Position; pellet.Result2 = hit.Instance; pellet.Result3 = hit.Normal
        pellet.Position = hit.Position; pellet.Instance = hit.Instance; pellet.Normal = hit.Normal
        pellet.HitPos = hit.Position; pellet.HitPart = hit.Instance; pellet.HitNormal = hit.Normal
        pellet.AimPosition = hit.Position
        pellet.Distance = hit.Distance; pellet.Material = hit.Material
        return pellet
    end

    local function redirectPhysicalPellets(pellets, context, aim, handle, preserveSpread, reportedOrigin)
        local center, count = Vector3.zero, 0
        if preserveSpread then
            for _, pellet in ipairs(pellets) do
                if type(pellet) == "table" and typeof(pellet.AimPosition) == "Vector3" then
                    center = center + pellet.AimPosition
                    count = count + 1
                end
            end
        end
        if count > 0 then center = center / count end
        local spreadScale = 1
        if count > 0 and context then
            -- GunClient places AimPosition at the weapon's full range.
            -- Preserve its angular spread at the target's actual distance.
            local sourceDistance = (center - context.origin).Magnitude
            if sourceDistance > 0.001 then
                spreadScale = math.min((aim - context.origin).Magnitude / sourceDistance, 1)
            end
        end
        -- If the target center is valid, every pellet must have a valid
        -- redirected path. Spread can push an individual pellet into a wall
        -- or beyond range; use the already validated center in that case.
        local centerHit = validatedTargetHit(context, aim)
        local changed, redirected = false, table.clone(pellets)
        for i, pellet in ipairs(pellets) do
            local originalPos = resultPosition(pellet)
            local offset = count > 0 and type(pellet) == "table" and typeof(pellet.AimPosition) == "Vector3"
                and (pellet.AimPosition - center) * spreadScale or Vector3.zero
            local hit = centerHit and (validatedTargetHit(context, aim + offset) or centerHit)
            if hit and (type(pellet) == "table" or typeof(pellet) == "RaycastResult") then
                redirected[i] = physicalPellet(pellet, hit)
                queueVisualShot(originalPos, hit.Position, handle, reportedOrigin)
                changed = true
            else
                -- No legal target path or unsupported pellet shape.
                queueVisualShot(originalPos, originalPos, handle, reportedOrigin)
            end
        end
        return changed and redirected or pellets, changed
    end

    local mt      = getrawmetatable(game)
    local old_nc  = mt.__namecall
    local old_idx = mt.__index
    setreadonly(mt, false)
    mt.__index = newcclosure(function(self, key) return old_idx(self, key) end)
    mt.__namecall = newcclosure(function(self, ...)
        if getnamecallmethod() ~= "FireServer" or checkcaller() then return old_nc(self, ...) end
        local args = table.pack(...)
        if typeof(args[1]) == "string" and typeof(args[2]) == "Vector3" and not mouse_remote then
            mouse_remote = self; mouse_arg = args[1]
        end
        local isShot = args[1] == "ShootGun" or args[1] == "backdoor"
        if isShot and enabled() and targeting and saMethod() == "ShootGun" then
            local aim = target_pos
            local reportedOrigin = shotgunOriginVariant() and args[3] or nil
            local context = shotContext(args[2], target_char, target_part, reportedOrigin)
            local visualOrigin = context and context.origin or nil
            if type(args[4]) == "table" then
                args[4] = redirectPhysicalPellets(args[4], context, aim, args[2], not cluster(), visualOrigin)
            elseif args[1] == "ShootGun" and typeof(args[4]) == "Vector3" and type(args[5]) == "table" then
                local changed
                args[5], changed = redirectPhysicalPellets(args[5], context, aim, args[2], false, visualOrigin)
                if changed then args[4] = aim end
            elseif typeof(args[5]) == "Vector3" then
                local originalPos = args[5]
                local hit = validatedTargetHit(context, aim)
                if hit then
                    args[5] = hit.Position; args[6] = hit.Instance; args[7] = hit.Normal
                    queueVisualShot(originalPos, hit.Position, args[2], visualOrigin)
                else
                    queueVisualShot(originalPos, originalPos, args[2], visualOrigin)
                end
            end
        end
        if isShot then
            local mult = dmgMult()
            if mult > 1 and type(args[9]) == "number" then args[9] = args[9] * mult end
            if rapidfire() then
                for _ = 1, extraShots(args[2]) do old_nc(self, table.unpack(args, 1, args.n)) end
            end
        end
        return old_nc(self, table.unpack(args, 1, args.n))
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

    local function updateTracer(part, from, to, color)
        local dir = to - from
        if dir.Magnitude < 1 then
            if part then part.Transparency = 1 end
            return part
        end
        if not part or not part.Parent then
            part = Instance.new("Part")
            part.Name = "AVTracer"
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.Shape = Enum.PartType.Cylinder
            part.Material = Enum.Material.Neon
            part.BrickColor = BrickColor.new(color)
            part.Parent = Ignored
        end
        local len = math.clamp(dir.Magnitude, 5, 500)
        part.Size = Vector3.new(len, 0.08, 0.08)
        part.CFrame = CFrame.new(from, from + dir.Unit) * CFrame.new(0, 0, -len * 0.5) * CFrame.Angles(0, math.pi / 2, 0)
        part.Transparency = 0.2
        return part
    end

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        local kCode = keyOf(Values[AV .. "AimViewer Key"] or "RightControl")
        if kCode and inp.KeyCode == kCode then
            Values[AV .. "AimViewer Enabled"] = not Values[AV .. "AimViewer Enabled"]
        end
    end))

    local selfTracer, targetTracer = nil, nil
    track(RunService.RenderStepped:Connect(function()
        if not avEnabled() then
            if selfTracer then selfTracer.Transparency = 1 end
            if targetTracer then targetTracer.Transparency = 1 end
            return
        end
        local char = lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local handle = hum and hum.Health > 0 and getHandle(char)
        local aim = handle and getAimPos(char, true)
        if handle and aim then
            selfTracer = updateTracer(selfTracer, handle.Position, aim, "Bright green")
        elseif selfTracer then
            selfTracer.Transparency = 1
        end

        local found = false
        local avName = (Values[AV .. "Watch Target"] or ""):match("^%s*(.-)%s*$")
        if avName ~= "" then
            local low = avName:lower()
            for _, tp in ipairs(Players:GetPlayers()) do
                if tp ~= lp and (tp.Name:lower() == low or tp.DisplayName:lower() == low
                    or tp.Name:lower():find(low, 1, true)) then
                    local targetChar = tp.Character
                    local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
                    local targetHandle = targetHum and targetHum.Health > 0 and getHandle(targetChar)
                    local targetAim = targetHandle and getAimPos(targetChar, false)
                    if targetHandle and targetAim then
                        targetTracer = updateTracer(targetTracer, targetHandle.Position, targetAim, "Bright red")
                        found = true
                    end
                    break
                end
            end
        end
        if not found and targetTracer then targetTracer.Transparency = 1 end
    end))

    track({ Disconnect = function()
        if selfTracer   then pcall(function() selfTracer:Destroy()   end) end
        if targetTracer then pcall(function() targetTracer:Destroy() end) end
    end })

    -- A real shot from any of the three guns starts the two remaining native shots.
    local TR = "Aim/TR/"
    local tripleRunning, tripleStopped, tripleFocused, tripleToggled = false, false, true, false
    local tripleSequence, tripleIndex, triplePhase = nil, 0, nil
    local tripleOriginal, tripleCharacter, tripleHumanoid, tripleAmmoBefore
    local tripleNextAt, tripleDeadline, triplePulse = 0, 0, nil
    local tripleTriggerReadyAt = 0
    local tripleLastShot = setmetatable({}, {__mode = "k"})
    local tripleLastAmmo = setmetatable({}, {__mode = "k"})
    local tripleWatched = setmetatable({}, {__mode = "k"})
    local triplePending
    local tripleGui = game:GetService("GuiService")
    local tripleNames = {"[Revolver]", "[Double-Barrel SG]", "[TacticalShotgun]"}
    local function tripleCooldown(tool)
        local value = tool:FindFirstChild("ShootingCooldown")
        local cooldown = value and (value:IsA("NumberValue") or value:IsA("IntValue"))
            and value.Value or tool:GetAttribute("ShootingCooldown")
        if type(cooldown) ~= "number" or cooldown ~= cooldown
            or cooldown < 0 or cooldown == math.huge then return 0.1 end
        return cooldown
    end
    local function tripleArmed()
        if tripleStopped or __DES_DEAD[1] or not Values[TR .. "Triple Shot Enabled"]
            or not tripleFocused or tripleGui.MenuIsOpen or UserInputService:GetFocusedTextBox() then return false end
        local mode = Values[TR .. "Triple Shot Mode"] or "Always"
        if mode == "Always" then return true end
        if mode == "Toggle" then return tripleToggled end
        local key = keyOf(Values[TR .. "Triple Shot Key"] or "V")
        return key and UserInputService:IsKeyDown(key) or false
    end
    local function tripleRelease()
        if triplePulse then
            local tool = triplePulse
            triplePulse = nil
            pcall(function() tool:Deactivate() end)
        end
    end
    local function tripleStop(restore)
        if tripleRunning then
            -- Give the original tool a short moment to settle before triggerbot can fire again.
            tripleTriggerReadyAt = os.clock() + 0.12
        end
        tripleRelease()
        local original, character, humanoid = tripleOriginal, tripleCharacter, tripleHumanoid
        tripleRunning, tripleSequence, triplePhase, triplePending = false, nil, nil, nil
        tripleOriginal, tripleCharacter, tripleHumanoid = nil, nil, nil
        if restore and not tripleStopped and character and character == lp.Character
            and humanoid and humanoid.Health > 0 then
            if original and (original.Parent == character or original.Parent == lp.Backpack) then
                pcall(function() humanoid:EquipTool(original) end)
            else
                pcall(function() humanoid:UnequipTools() end)
            end
        end
    end
    local function tripleTool(character, name, allowEmpty)
        local tool = character:FindFirstChild(name) or lp.Backpack:FindFirstChild(name)
        local handle = tool and tool:FindFirstChild("Handle")
        local ammo = tool and tool:FindFirstChild("Ammo")
        local range = tool and tool:FindFirstChild("Range")
        if not tool or not tool.Enabled or not handle or not handle:IsA("BasePart")
            or not ammo or not (ammo:IsA("IntValue") or ammo:IsA("NumberValue"))
            or (not allowEmpty and ammo.Value < 1)
            or not range or not (range:IsA("NumberValue") or range:IsA("IntValue")) or range.Value <= 0 then return nil end
        return tool, ammo
    end
    local function tripleStart(first)
        if tripleRunning or not tripleArmed() then return end
        local character = lp.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 or first.Parent ~= character then return end
        local effects = character:FindFirstChild("BodyEffects")
        for _, flagName in ipairs({"K.O", "Dead", "Reload", "Cuff", "Shop"}) do
            local flag = effects and effects:FindFirstChild(flagName)
            if flag and flag:IsA("BoolValue") and flag.Value then return end
        end
        local sequence = {}
        local firstIndex
        for index, name in ipairs(tripleNames) do
            local tool = tripleTool(character, name, name == first.Name)
            if not tool then return end
            sequence[index] = tool
            if tool == first then firstIndex = index end
        end
        if not firstIndex then return end
        local following = {
            sequence[firstIndex % #sequence + 1],
            sequence[(firstIndex + 1) % #sequence + 1],
        }
        tripleOriginal = first
        tripleCharacter, tripleHumanoid = character, humanoid
        tripleSequence, tripleIndex, triplePhase = following, 1, "equip"
        tripleNextAt, tripleDeadline = os.clock(), os.clock() + 0.6
        tripleRunning = true
    end
    track(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or tripleStopped then return end
        local key = keyOf(Values[TR .. "Triple Shot Key"] or "V")
        if key and input.KeyCode == key and Values[TR .. "Triple Shot Mode"] == "Toggle" then
            tripleToggled = not tripleToggled
            if not tripleToggled and tripleRunning then tripleStop(true) end
        end
    end))
    track(UserInputService.WindowFocusReleased:Connect(function()
        tripleFocused = false
        triplePending = nil
        if tripleRunning then tripleStop(true) end
    end))
    track(UserInputService.WindowFocused:Connect(function() tripleFocused = true end))
    track(UserInputService.TextBoxFocused:Connect(function()
        triplePending = nil
        if tripleRunning then tripleStop(true) end
    end))
    local function tripleWatch(tool)
        if not tool or tripleWatched[tool] then return end
        local ammo = tool:FindFirstChild("Ammo")
        if not ammo then return end
        tripleLastAmmo[tool] = ammo.Value
        tripleWatched[tool] = tool.Activated:Connect(function()
            if tool.Parent == lp.Character then
                local nextShot = os.clock() + math.max(tripleCooldown(tool), 0.03)
                tripleLastShot[tool] = math.max(tripleLastShot[tool] or 0, nextShot)
            end
            if tripleRunning or triplePending or not tripleArmed()
                or tool.Parent ~= lp.Character then return end
            local current = ammo.Value
            triplePending = {
                tool = tool, character = lp.Character,
                before = math.max(current, tripleLastAmmo[tool] or current),
                deadline = os.clock() + 0.3,
            }
        end)
    end
    track(RunService.Heartbeat:Connect(function()
        local now = os.clock()
        local characterNow = lp.Character
        if characterNow and lp.Backpack then
            for _, name in ipairs(tripleNames) do
                local tool = characterNow:FindFirstChild(name) or lp.Backpack:FindFirstChild(name)
                tripleWatch(tool)
                if tool then
                    local ammo = tool:FindFirstChild("Ammo")
                    if ammo then tripleLastAmmo[tool] = ammo.Value end
                end
            end
        end
        for tool, connection in pairs(tripleWatched) do
            if tool.Parent ~= characterNow and tool.Parent ~= lp.Backpack then
                connection:Disconnect()
                tripleWatched[tool], tripleLastAmmo[tool] = nil, nil
            end
        end
        if triplePending then
            local pending = triplePending
            local ammo = pending.tool:FindFirstChild("Ammo")
            if not tripleArmed() or pending.character ~= lp.Character
                or not ammo or now > pending.deadline then
                triplePending = nil
                tripleTriggerReadyAt = now + 0.12
            elseif ammo.Value < pending.before then
                triplePending = nil
                tripleTriggerReadyAt = now + 0.12
                tripleStart(pending.tool)
            end
        end
        if not tripleRunning then return end
        local character, humanoid = tripleCharacter, tripleHumanoid
        if not tripleArmed()
            or character ~= lp.Character or not humanoid or humanoid.Health <= 0
            then
            tripleStop(true); return
        end
        local tool = tripleSequence[tripleIndex]
        if not tool then tripleStop(true); return end
        if now > tripleDeadline then tripleStop(true); return end
        if triplePhase == "equip" then
            local valid = tripleTool(character, tool.Name)
            if valid ~= tool then tripleStop(true); return end
            pcall(function() humanoid:EquipTool(tool) end)
            triplePhase, tripleNextAt = "ready",
                now + (tool.Name == "[TacticalShotgun]" and 0.05 or 0)
        elseif triplePhase == "ready" then
            if tool.Parent ~= character then
                if now + 0.04 > tripleDeadline then tripleStop(true) end
                return
            end
            if now < tripleNextAt then return end
            local _, ammo = tripleTool(character, tool.Name)
            if not ammo then tripleStop(true); return end
            local cooldown = tripleCooldown(tool)
            if now < (tripleLastShot[tool] or 0) then return end
            tripleAmmoBefore = ammo.Value
            local ok = pcall(function() tool:Activate() end)
            if not ok then tripleStop(true); return end
            triplePulse = tool
            tripleLastShot[tool] = now + math.max(cooldown, 0.03)
            triplePhase, tripleNextAt = "confirm", now
            tripleDeadline = now + 0.35
        elseif triplePhase == "confirm" then
            if now < tripleNextAt then return end
            tripleRelease()
            if tool.Parent ~= character then tripleStop(false); return end
            local ammo = tool:FindFirstChild("Ammo")
            if ammo and ammo.Value < tripleAmmoBefore then
                tripleIndex += 1
                if tripleIndex > #tripleSequence then tripleStop(true); return end
                triplePhase, tripleDeadline = "equip", now + 1
            end
        end
    end))
    track({Disconnect = function()
        tripleStopped = true
        tripleStop(false)
        for _, connection in pairs(tripleWatched) do connection:Disconnect() end
    end})

    -- ── Triggerbot ────────────────────────────────────────────────────────────
    do
    -- Pure timing state: no delayed firing jobs survive a changed target/tool.
    local function newTriggerState()
        local state = {nextShot = setmetatable({}, {__mode = "k"}), stopped = false}
        function state:reset()
            self.player, self.character, self.tool, self.policy = nil, nil, nil, nil
            self.acquiredAt, self.fired = nil, false
        end
        function state:stop()
            self.stopped = true
            self:reset()
            table.clear(self.nextShot)
        end
        function state:noteShot(tool, now, interval)
            self.nextShot[tool] = math.max(self.nextShot[tool] or 0, now + interval)
        end
        function state:ready(now, candidate, policy, delay, once)
            if self.stopped or not candidate then self:reset(); return false end
            if self.player ~= candidate.player or self.character ~= candidate.character
                or self.tool ~= candidate.tool or self.policy ~= policy then
                self.player, self.character, self.tool = candidate.player, candidate.character, candidate.tool
                self.policy, self.acquiredAt, self.fired = policy, now, false
            end
            if once and self.fired then return false end
            return now >= self.acquiredAt + delay and now >= (self.nextShot[candidate.tool] or 0)
        end
        function state:consume(now, tool, interval)
            self.fired = true
            self:noteShot(tool, now, interval)
        end
        state:reset()
        return state
    end

    local TB = "Aim/TB/"
    -- Preserve the previous radius settings, whose old label implied aim movement.
    if Values[TB .. "Magnetic FOV"] ~= nil then
        Values[TB .. "Limit Target FOV"] = Values[TB .. "Magnetic FOV"]
        Values[TB .. "Magnetic FOV"] = nil
    end
    if Values[TB .. "Magnetic Radius"] ~= nil then
        Values[TB .. "Target FOV Radius"] = Values[TB .. "Magnetic Radius"]
        Values[TB .. "Magnetic Radius"] = nil
    end
    local function tbNumber(name, default, low, high)
        local value = Values[TB .. name]
        if type(value) ~= "number" or value ~= value then return default end
        return math.clamp(value, low, high)
    end
    local tbState = newTriggerState()
    local tbStopped, tbFocused, tbHeldKey = false, true, nil
    local tbPulse, tbPulseAt = nil, 0
    local tbTools = setmetatable({}, {__mode = "k"})
    local tbFriends = setmetatable({}, {__mode = "k"})
    local tbGuiService = game:GetService("GuiService")

    local function tbRelease()
        if tbPulse then
            local tool = tbPulse
            tbPulse = nil
            pcall(function() tool:Deactivate() end)
        end
    end
    local function tbReset()
        tbState:reset()
        tbRelease()
    end
    local function tbBlockedByInput()
        return not tbFocused or tbGuiService.MenuIsOpen
            or (Values[TB .. "Pause While Typing"] ~= false and UserInputService:GetFocusedTextBox() ~= nil)
    end
    local function tbActive()
        if tbStopped or __DES_DEAD[1] or not Values[TB .. "Triggerbot Enabled"] or tbBlockedByInput() then return false end
        if Values[TB .. "Trigger Mode"] == "Hold" then
            local key = keyOf(Values[TB .. "Triggerbot Key"] or "Z")
            return key and tbHeldKey == key and UserInputService:IsKeyDown(key)
        end
        return true
    end

    local function tbFriend(player, now)
        local cached = tbFriends[player]
        if cached and (cached.pending or now < cached.expires) then return cached.value end
        local request = {pending = true, expires = now + 30}
        tbFriends[player] = request
        -- Friendship lookup can yield; never stall/re-enter the firing loop.
        task.spawn(function()
            local ok, value = pcall(function() return lp:IsFriendsWith(player.UserId) end)
            if tbStopped or __DES_DEAD[1] or tbFriends[player] ~= request then return end
            request.pending = false
            if ok then request.value = value end
            request.expires = os.clock() + (ok and 30 or 5)
        end)
        return request.value
    end

    local function tbWeapon(character, now)
        local tool = character:FindFirstChildWhichIsA("Tool")
        if not tool or not tool.Enabled then return nil end
        local info = tbTools[tool]
        if not info or info.handle.Parent ~= tool or info.ammo.Parent ~= tool then
            local handle = tool:FindFirstChild("Handle")
            local ammo = tool:FindFirstChild("Ammo") or tool:FindFirstChild("ammo") or tool:FindFirstChild("AMMO")
            if not handle or not handle:IsA("BasePart") or not ammo
                or not (ammo:IsA("IntValue") or ammo:IsA("NumberValue")) then return nil end
            info = {handle = handle, ammo = ammo, name = tool.Name:lower(), lastAmmo = ammo.Value}
            tbTools[tool] = info
        end
        local cooldownValue = tool:FindFirstChild("ShootingCooldown")
        local cooldown = cooldownValue and (cooldownValue:IsA("NumberValue") or cooldownValue:IsA("IntValue"))
            and cooldownValue.Value or tool:GetAttribute("ShootingCooldown")
        if type(cooldown) ~= "number" or cooldown ~= cooldown or cooldown < 0 or cooldown == math.huge then cooldown = 0.1 end
        local interval = math.max(tbNumber("Shot Interval (ms)", 100, 30, 2000) / 1000, cooldown)
        local ammoCount = info.ammo.Value
        if ammoCount < info.lastAmmo then tbState:noteShot(tool, now, interval) end
        info.lastAmmo = ammoCount
        if ammoCount < 1 then return nil end
        local allowed = Values[TB .. "Allowed Weapon"] or "Any"
        if allowed ~= "Any" then
            local name = info.name
            local matches = (allowed == "Revolver" and name:find("revolver", 1, true))
                or (allowed == "Double Barrel" and (name:find("double", 1, true) or name:find("barrel", 1, true)))
                or (allowed == "Tactical" and name:find("tact", 1, true))
            if not matches then return nil end
        end
        return tool, info, interval
    end

    local function tbPlayerFromPart(part)
        local ancestor = part
        while ancestor and ancestor ~= workspace do
            if ancestor:IsA("Model") then
                local player = Players:GetPlayerFromCharacter(ancestor)
                if player then return player, ancestor end
            end
            ancestor = ancestor.Parent
        end
    end
    local function tbCandidate(tool, info, now)
        local player, character, part, aim
        local silentActive = enabled() and targeting and saMethod() == "ShootGun"
        if Values[TB .. "Use Silent Aim Target"] then
            if not silentActive then return nil end
            character, part, aim = target_char, target_part, target_pos
            player = character and Players:GetPlayerFromCharacter(character)
        else
            part = mouse2.Target
            if not part then return nil end
            player, character = tbPlayerFromPart(part)
            aim = mouse2.Hit.Position
            if silentActive then
                -- Validate the person/part the existing silent hook will actually use.
                if character ~= target_char then return nil end
                part, aim = target_part, target_pos
            end
        end
        if not player or player == lp or not character or not part or not part:IsA("BasePart") then return nil end
        if not isAlive(character) or (kochk() and isKOd(player)) then return nil end
        if teamcheck() and lp.Team ~= nil and lp.Team == player.Team then return nil end
        if friendchk() and tbFriend(player, now) ~= false then return nil end
        if crewchk() and sameCrew(player) then return nil end
        if Values[TB .. "Priority Only"] and (not STATUS or STATUS.get(player) ~= "enemy") then return nil end
        if Values[TB .. "ForceField Check"] ~= false and character:FindFirstChildOfClass("ForceField") then return nil end
        local region = Values[TB .. "Hit Region"] or "Any"
        if region == "Head" and part.Name ~= "Head" then return nil end
        if region == "Torso" and part.Name ~= "Torso" and part.Name ~= "UpperTorso" and part.Name ~= "LowerTorso" then return nil end
        if Values[TB .. "Limit Target FOV"] then
            local camera = workspace.CurrentCamera
            if not camera then return nil end
            -- WorldToScreenPoint and GetMouseLocation both include the GUI inset.
            local screen, visible = camera:WorldToScreenPoint(aim)
            if not visible or screen.Z <= 0 then return nil end
            local radius = tbNumber("Target FOV Radius", 100, 10, 600)
            if (Vector2.new(screen.X, screen.Y) - UserInputService:GetMouseLocation()).Magnitude > radius then return nil end
        end
        local context = shotContext(info.handle, character, part)
        if not context then return nil end
        context.range = math.min(context.range, tbNumber("Max Distance", 500, 1, 1000))
        if not validatedTargetHit(context, aim) then return nil end
        return {player = player, character = character, tool = tool}
    end

    local tbOwnBlockingFlags = {"K.O", "Dead", "Reload", "Cuff", "Shop", "Attacking", "eating/drinking"}
    local function tbStep()
        local now = os.clock()
        if tbPulse and now > tbPulseAt then tbRelease() end
        if triplePending or tripleRunning or now < tripleTriggerReadyAt or not tbActive() then tbReset(); return end
        local character = lp.Character
        if not character or not isAlive(character) or _G.GUN_COMBAT_TOGGLE then tbReset(); return end
        local effects = character:FindFirstChild("BodyEffects")
        if effects then
            for _, name in ipairs(tbOwnBlockingFlags) do
                local flag = effects:FindFirstChild(name)
                if flag and flag:IsA("BoolValue") and flag.Value then tbReset(); return end
            end
        end
        local tool, info, interval = tbWeapon(character, now)
        if not tool then tbReset(); return end
        local candidate = tbCandidate(tool, info, now)
        local mode = Values[TB .. "Trigger Mode"] or "Toggle"
        local policy = mode .. ":" .. tostring(Values[TB .. "Use Silent Aim Target"] == true)
            .. ":" .. (Values[TB .. "Hit Region"] or "Any")
        if not tbState:ready(now, candidate, policy, tbNumber("Delay (ms)", 100, 0, 1000) / 1000,
            Values[TB .. "Single Shot per Target"] == true) then return end
        -- All eligibility checks above happen in this same non-yielding frame.
        local ok, err = pcall(function() tool:Activate() end)
        if ok then
            tbState:consume(now, tool, interval)
            tbPulse, tbPulseAt = tool, now
        else
            tbState:noteShot(tool, now, interval)
            error("Tool activation failed: " .. tostring(err))
        end
    end
    local tbLastWarning = -math.huge
    track(RunService.Heartbeat:Connect(function()
        if tbStopped or __DES_DEAD[1] then tbReset(); return end
        local ok, err = pcall(tbStep)
        if not ok then
            tbReset()
            if os.clock() - tbLastWarning > 5 then
                tbLastWarning = os.clock()
                warn("[EXORA] Trigger paused:", err)
            end
        end
    end))

    track(UserInputService.InputBegan:Connect(function(input, processed)
        if tbStopped or __DES_DEAD[1] or processed or tbBlockedByInput() then return end
        local key = keyOf(Values[TB .. "Triggerbot Key"] or "Z")
        if key and input.KeyCode == key then
            tbHeldKey = key
            if (Values[TB .. "Trigger Mode"] or "Toggle") == "Toggle" and Values[TB .. "Hotkey Enable"] then
                Values[TB .. "Triggerbot Enabled"] = not Values[TB .. "Triggerbot Enabled"]
                tbReset()
            end
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.KeyCode == tbHeldKey then
            tbHeldKey = nil
            if Values[TB .. "Trigger Mode"] == "Hold" then tbReset() end
        end
    end))
    track(UserInputService.WindowFocusReleased:Connect(function()
        tbFocused, tbHeldKey = false, nil
        tbReset()
    end))
    track(UserInputService.WindowFocused:Connect(function() tbFocused = true; tbReset() end))
    track(UserInputService.TextBoxFocused:Connect(function()
        if Values[TB .. "Pause While Typing"] ~= false then tbHeldKey = nil; tbReset() end
    end))

    -- Only a game-supplied killer tag can identify the killer. Proximity cannot.
    local tbLifeConnections = {}
    local function tbDisconnectLife()
        for _, connection in ipairs(tbLifeConnections) do connection:Disconnect() end
        table.clear(tbLifeConnections)
    end
    local function tbBindLife(character)
        tbHeldKey = nil
        tbReset()
        tbDisconnectLife()
        local boundHumanoid
        local function bind(humanoid)
            if boundHumanoid or not humanoid:IsA("Humanoid") then return end
            boundHumanoid = humanoid
            table.insert(tbLifeConnections, humanoid.Died:Connect(function()
                tbReset()
                if tbStopped or __DES_DEAD[1] or not Values[TB .. "Kill Tracking"] or not STATUS then return end
                local tag = humanoid:FindFirstChild("creator") or humanoid:FindFirstChild("Creator")
                local killer = tag and tag:IsA("ObjectValue") and tag.Value
                if killer and killer:IsA("Model") then killer = Players:GetPlayerFromCharacter(killer) end
                if killer and killer:IsA("Player") and killer ~= lp and killer.Parent == Players then
                    STATUS.set(killer, "enemy")
                end
            end))
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid then bind(humanoid) end
        table.insert(tbLifeConnections, character.ChildAdded:Connect(bind))
        table.insert(tbLifeConnections, character.ChildRemoved:Connect(function(child)
            if child:IsA("Tool") then tbReset() end
        end))
    end
    track(lp.CharacterAdded:Connect(tbBindLife))
    if lp.Character then tbBindLife(lp.Character) end
    track({Disconnect = function()
        tbStopped = true
        tbHeldKey = nil
        tbState:stop()
        tbRelease()
        tbDisconnectLife()
        table.clear(tbTools)
        table.clear(tbFriends)
    end})

    end

end

-- ---------------------------------------------------------------- loader + start

local LAST_UPDATE = "08.12.2025"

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
