local ENV = (getgenv and getgenv()) or _G
if ENV.EXORA and ENV.EXORA.Unload then pcall(ENV.EXORA.Unload) end
if ENV.__SALEGACY_DEAD then ENV.__SALEGACY_DEAD[1] = true end
local __SALEGACY_DEAD = {false}
ENV.__SALEGACY_DEAD = __SALEGACY_DEAD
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
            S("Prediction", 140,   0, 500, ""),   -- stored ×1000 (140 = 0.140 s)
            K("Toggle Key", "RightAlt"),
        }},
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

    local function saMethod() return "ShootGun" end
    local function dmgMult() return 1 end
    local function rapidfire() return false end
    local function extraShots() return 0 end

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
        if visualStopped or __SALEGACY_DEAD[1] then return end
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
        if visualStopped or __SALEGACY_DEAD[1] then return end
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
        if visualStopped or __SALEGACY_DEAD[1] or not enabled() or saMethod() ~= "ShootGun" then return end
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
