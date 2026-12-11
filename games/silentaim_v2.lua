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
            T("Limit Target FOV",    false),
            T("Pause While Typing", true),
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

    local function saMethod() return "ShootGun" end
    local function dmgMult() return 1 end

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
        if visualStopped or __SAV2_DEAD[1] then return end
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

    local function queueVisualShot(original, redirected, handle)
        if visualStopped or __SAV2_DEAD[1] then return end
        local from = resultPosition(original)
        if not from or typeof(redirected) ~= "Vector3" then return end
        -- Only capture data here. Do not call Instance methods, render, or yield:
        -- this function runs before old_nc forwards the original FireServer.
        visualShots[#visualShots + 1] = {
            from = from, to = redirected, handle = handle, time = os.clock(),
        }
        if #visualShots > VISUAL_LIMIT then table.remove(visualShots, 1) end
    end

    track(workspace.DescendantAdded:Connect(function(obj)
        if visualStopped or __SAV2_DEAD[1] or not enabled() or saMethod() ~= "ShootGun" then return end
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
    -- Cache unbound engine methods BEFORE installing __namecall. Calling these
    -- with an explicit receiver avoids overwriting the active FireServer method.
    local shotIsA = game.IsA
    local shotFindChild = game.FindFirstChild
    local shotGetAttribute = game.GetAttribute
    local shotIsDescendant = game.IsDescendantOf
    local shotFindAncestor = game.FindFirstAncestorOfClass
    local shotFindClass = game.FindFirstChildOfClass
    local shotRaycast = workspace.Raycast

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

    local function shotContext(handle, character, part)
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
            if not muzzle or not shotIsA(muzzle, "Attachment") then return nil end
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            -- These rays test obstruction, not current-body intersection: the
            -- predicted point may be ahead of the target's current position.
            -- Excluding the target lets both finite segments reach their ends.
            local ignored = shotFindChild(workspace, "Ignored")
            params.FilterDescendantsInstances = ignored and {localChar, character, ignored} or {localChar, character}
            params.IgnoreWater = true
            return {origin = muzzle.WorldPosition, range = math.min(range, 15000),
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

    local function redirectPhysicalPellets(pellets, context, aim, handle, preserveSpread)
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
        local changed, redirected = false, table.clone(pellets)
        for i, pellet in ipairs(pellets) do
            local originalPos = resultPosition(pellet)
            local offset = count > 0 and type(pellet) == "table" and typeof(pellet.AimPosition) == "Vector3"
                and (pellet.AimPosition - center) or Vector3.zero
            local hit = validatedTargetHit(context, aim + offset)
            if hit and (type(pellet) == "table" or typeof(pellet) == "RaycastResult") then
                redirected[i] = physicalPellet(pellet, hit)
                queueVisualShot(originalPos, hit.Position, handle)
                changed = true
            else
                -- Release the pending original visual without a delayed flash.
                queueVisualShot(originalPos, originalPos, handle)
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
            local context = shotContext(args[2], target_char, target_part)
            if type(args[4]) == "table" then
                args[4] = redirectPhysicalPellets(args[4], context, aim, args[2], not cluster())
            elseif args[1] == "ShootGun" and typeof(args[4]) == "Vector3" and type(args[5]) == "table" then
                local changed
                args[5], changed = redirectPhysicalPellets(args[5], context, aim, args[2], false)
                if changed then args[4] = aim end
            elseif typeof(args[5]) == "Vector3" then
                local originalPos = args[5]
                local hit = validatedTargetHit(context, aim)
                if hit then
                    args[5] = hit.Position; args[6] = hit.Instance; args[7] = hit.Normal
                    queueVisualShot(originalPos, hit.Position, args[2])
                else
                    queueVisualShot(originalPos, originalPos, args[2])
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
    do
    local function kochk() return Values["Aim/TB/KO Check"] ~= false end
    local function isKOd(player)
        local effects = player.Character and player.Character:FindFirstChild("BodyEffects")
        local flag = effects and (effects:FindFirstChild("K.O") or effects:FindFirstChild("KO"))
        return flag and flag:IsA("BoolValue") and flag.Value == true
    end
    local function friendchk() return false end
    local function crewchk() return false end
    local function sameCrew(_) return false end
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
        if tbStopped or __SAV2_DEAD[1] or not Values[TB .. "Triggerbot Enabled"] or tbBlockedByInput() then return false end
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
            if tbStopped or __SAV2_DEAD[1] or tbFriends[player] ~= request then return end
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
        if not tbActive() then tbReset(); return end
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
        if tbStopped or __SAV2_DEAD[1] then tbReset(); return end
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
        if tbStopped or __SAV2_DEAD[1] or processed or tbBlockedByInput() then return end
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
                if tbStopped or __SAV2_DEAD[1] or not Values[TB .. "Kill Tracking"] or not STATUS then return end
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
