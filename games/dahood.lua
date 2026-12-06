--==============================================================================
-- EXORA game script: Da Hood
--   Ported from Hexploit V2 by Affeboy. All features rewritten for the EXORA
--   framework — same logic, clean lifecycle, proper track() cleanup.
--==============================================================================
local ENV = (getgenv and getgenv()) or _G
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()
local T, S, D, K, B = EXORA.T, EXORA.S, EXORA.D, EXORA.K, EXORA.B
local COLN, colorFrom = EXORA.COLN, EXORA.colorFrom

-- ---------------------------------------------------------------- helpers

local function gun_items()
    return {
        "[AK47]","[AK47 Ammo]","[AUG]","[AUG Ammo]","[AR]","[AR Ammo]",
        "[Chicken]","[Double-Barrel SG]","[Double-Barrel SG Ammo]",
        "[Drum-Shotgun]","[Drum-Shotgun Ammo]","[DrumGun]","[DrumGun Ammo]",
        "[Glock]","[Glock Ammo]","[LMG]","[LMG Ammo]","[P90]","[P90 Ammo]",
        "[Revolver]","[Revolver Ammo]","[RPG]","[RPG Ammo]","[Rifle]","[Rifle Ammo]",
        "[Shotgun]","[Shotgun Ammo]","[Silencer]","[Silencer Ammo]",
        "[SilencerAR]","[SilencerAR Ammo]","[SMG]","[SMG Ammo]",
        "[TacticalShotgun]","[TacticalShotgun Ammo]","[Taser]",
        "[Armor]","[Fire Armor]","[Grenade]",
    }
end

-- ---------------------------------------------------------------- menu rows

local SHOP_ITEMS = gun_items()

local PAGES = {
    -- ══════════════════════════════════ COMBAT ═══════════════════════════════
    { name = "Combat", id = "Combat", icon = "crosshair", tabs = {
        { name = "Aimlock", id = "AL", left = {
            T("Aimlock Enabled",   false),
            T("Ragelock",          false),
            T("Orbit",             false),
            T("Highlights",        false),
            T("Skip KO / Grabbed", true),
            K("Toggle Key",        "C"),
        }, right = {
            S("FOV",          250, 50, 600, " px"),
            S("Smoothness",   0,   0, 100, "%"),
            S("Prediction",   0,   0, 500, ""),
            S("Orbit Speed",  10,  1, 100, ""),
            S("Orbit Radius", 8,   2, 30,  ""),
            D("Preview Color",  "Blue",   COLN),
            D("Locked Color",   "Red",    COLN),
        }},
        { name = "Triggerbot", id = "TB", left = {
            T("Enable Hotkey",  false),
            K("Trigger Key",    "Z"),
        }, right = {
            S("Trigger Delay",  100, 0, 1000, " ms"),
        }},
        { name = "Hitbox",  id = "HB", left = {
            T("Hitbox Expander", false),
            D("Hitbox Color",   "Black", COLN),
            D("Outline Color",  "Purple", COLN),
        }, right = {
            S("Hitbox Size",          16,  5,   37, ""),
            S("Hitbox Transparency",  80,  0,  100, "%"),
            S("Outline Transparency", 0,   0,  100, "%"),
        }},
        { name = "Rapid Fire", id = "RF", left = {
            T("Rapid Fire v1", false),
            T("Rapid Fire v2", false),
        }, right = {}},
    }},

    -- ══════════════════════════════════ VISUALS ═══════════════════════════════
    { name = "Visuals", id = "Visuals", icon = "scan", tabs = {
        { name = "ESP", id = "ESP", left = {
            T("Chams ESP",   false),
            D("Chams Color", "Bright red", COLN),
            T("Name ESP",    false),
            D("Name Display","Username", { "Username", "DisplayName" }),
            T("Tracers",     false),
            D("Tracer Origin","Bottom", { "Bottom", "Mouse", "Top", "Center" }),
            T("Mouse Follow Tracers", false),
            T("Cash ESP",    false),
        }, right = {}},
        { name = "Render", id = "Render", left = {
            T("Low GFX",     false),
            T("No Fog",      false),
            T("Fullbright",  false),
        }, right = {
            T("Ambience Tweaks", false),
            S("Brightness",  1,    0, 10,   ""),
            S("Fog End",     100000, 0, 100000, ""),
            S("Time of Day", 1200, 0, 2400, ""),
            D("Ambient Color",          "White",  COLN),
            D("Outdoor Ambient Color",  "White",  COLN),
            D("Fog Color",              "White",  COLN),
        }},
    }},

    -- ══════════════════════════════════ MOVEMENT ══════════════════════════════
    { name = "Movement", id = "Movement", icon = "rocket", tabs = {
        { name = "Speed / Fly", id = "SF", left = {
            T("Speed Enabled", false),
            K("Speed Key",    "V"),
            S("Speed Amount", 150, 16, 1000, ""),
            T("Fly Enabled",  false),
            K("Fly Key",      "B"),
            S("Fly Speed",    250, 16, 2000, ""),
        }, right = {
            T("Noclip Enabled", false),
            K("Noclip Key",   "N"),
            T("Anti Slow",    false),
            T("Fake Macro",   false),
            K("Fake Macro Key","Q"),
            S("Macro Emote Duration", 160, 0, 250, " cs"),
            S("Macro Max Speed",      300, 16, 1000, ""),
            S("Macro Speed Increment", 175, 10, 1000, " /100"),
        }},
    }},

    -- ══════════════════════════════════ MISC ══════════════════════════════════
    { name = "Misc", id = "Misc", icon = "gear", tabs = {
        { name = "Stomp", id = "ST", left = {
            T("Auto Stomp",  false),
            K("Stomp Key",   "F"),
            S("Stomp Interval", 100, 0, 1000, " ms"),
            T("Tp Stomp",    false),
            K("Tp Stomp Key","G"),
            T("Anti Stomp",  false),
        }, right = {}},
        { name = "Misc", id = "MS", left = {
            T("No Seats",         false),
            T("Spin Bot",         false),
            S("Spin Speed",       50, 1, 150, ""),
            T("Infinite Zoom",    false),
            T("Avatar Forcefield",false),
            D("Forcefield Color", "Bright violet", COLN),
            B("Force Reset", "Reset", function() end),
            B("Chat Spy",    "Activate", function() end),
        }, right = {
            T("Auto Drop Cash",   false),
            T("Cash Aura",        false),
            S("Aura Range",       20, 5, 100, " st"),
            T("Auto Reload",      false),
            T("Silent Reload",    false),
        }},
        { name = "Codes", id = "CD", left = {
            B("Redeem All Codes", "Redeem", function() end),
        }, right = {}},
    }},

    -- ══════════════════════════════════ TELEPORT ══════════════════════════════
    { name = "Teleport", id = "Teleport", icon = "radar", tabs = {
        { name = "Shop", id = "SH", left = {
            D("Item",     "[Glock]", SHOP_ITEMS),
            B("Auto Buy", "Buy",     function() end),
        }, right = {}},
        { name = "Locations", id = "LOC", left = {
            B("Bank",         "TP", function() end),
            B("Police",       "TP", function() end),
            B("Hospital",     "TP", function() end),
            B("Prison",       "TP", function() end),
            B("Gun Store",    "TP", function() end),
            B("Burger King",  "TP", function() end),
            B("Gas Station",  "TP", function() end),
            B("Apartment",    "TP", function() end),
            B("Suburbs",      "TP", function() end),
            B("City",         "TP", function() end),
        }, right = {}},
    }},
}

-- ---------------------------------------------------------------- game logic

local function features(ctx)
    local Values, track = ctx.Values, ctx.track

    local Players          = game:GetService("Players")
    local RunService       = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local lp               = Players.LocalPlayer

    -- ── path shortcuts ──────────────────────────────────────────────────────
    local AL = "Combat/AL/"
    local TB = "Combat/TB/"
    local HB = "Combat/HB/"
    local RF = "Combat/RF/"
    local VS = "Visuals/ESP/"
    local RD = "Visuals/Render/"
    local SF = "Movement/SF/"
    local ST = "Misc/ST/"
    local MS = "Misc/MS/"
    local SH = "Teleport/SH/"
    local LOC = "Teleport/LOC/"

    local function v(key) return Values[key] end
    local function keyOf(n)
        if not n or n == "None" then return false end
        local ok, val = pcall(function() return Enum.KeyCode[n] end)
        return ok and val or false
    end

    -- ── KO / grabbed helper ─────────────────────────────────────────────────
    local function isKOorGrabbed(char)
        if not char then return false end
        local be = char:FindFirstChild("BodyEffects")
        if be then
            local ko = be:FindFirstChild("K.O") or be:FindFirstChild("KO")
            if ko and ko.Value then return true end
        end
        return char:FindFirstChild("GRABBING_CONSTRAINT") ~= nil
    end

    local function isAlive(char)
        local h = char and char:FindFirstChildOfClass("Humanoid")
        return h and h.Health > 0
    end

    -- ════════════════════════════════════════════════════════════════════════
    --  AIMLOCK
    -- ════════════════════════════════════════════════════════════════════════
    local cursorLocked   = false
    local targetHead     = nil
    local targetPlayer   = nil
    local orbitAngle     = 0

    -- Highlights
    local previewHL, lockedHL

    local function clearHighlights()
        if previewHL then pcall(function() previewHL:Destroy() end); previewHL = nil end
        if lockedHL  then pcall(function() lockedHL:Destroy()  end); lockedHL  = nil end
    end

    local function addHighlight(char, outlineC, fillC)
        local hl = Instance.new("Highlight")
        hl.Adornee       = char
        hl.OutlineColor  = outlineC
        hl.FillColor     = fillC
        hl.FillTransparency = 0.7
        hl.Parent        = char
        return hl
    end

    local function getClosestInFOV()
        local cam      = workspace.CurrentCamera
        local mousePos = UserInputService:GetMouseLocation()
        local fovPx    = v(AL .. "FOV") or 250
        local best, bd = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            local char = p.Character
            if not isAlive(char) then continue end
            if v(AL .. "Skip KO / Grabbed") and isKOorGrabbed(char) then continue end
            local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
            if not head then continue end
            local sc, on = cam:WorldToViewportPoint(head.Position)
            if not on then continue end
            local d = (Vector2.new(sc.X, sc.Y) - mousePos).Magnitude
            if d < fovPx and d < bd then best = p; bd = d end
        end
        return best
    end

    local function getLockPos(char)
        local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
        if not head then return nil end
        local root = char:FindFirstChild("HumanoidRootPart")
        local vel  = root and root.AssemblyLinearVelocity or Vector3.zero
        local pred = (v(AL .. "Prediction") or 0) / 1000
        return head.Position + vel * pred
    end

    -- FOV circle
    local fovCircle
    pcall(function()
        fovCircle           = Drawing.new("Circle")
        fovCircle.Visible   = false
        fovCircle.Thickness = 1.5
        fovCircle.NumSides  = 64
        fovCircle.Color     = Color3.fromRGB(120, 120, 120)
        fovCircle.Filled    = false
    end)

    track(RunService.Stepped:Connect(function(_, dt)
        local aimlockOn = v(AL .. "Aimlock Enabled")
        local mousePos  = UserInputService:GetMouseLocation()

        if fovCircle then
            fovCircle.Position = mousePos
            fovCircle.Radius   = v(AL .. "FOV") or 250
            fovCircle.Visible  = aimlockOn == true
        end

        if not aimlockOn then
            cursorLocked = false; targetHead = nil; targetPlayer = nil
            clearHighlights()
            return
        end

        -- Ragelock: auto-find closest
        if v(AL .. "Ragelock") then
            local t = getClosestInFOV()
            if t and t.Character then
                targetPlayer = t
                targetHead   = t.Character:FindFirstChild("Head") or t.Character:FindFirstChild("HumanoidRootPart")
                cursorLocked = true
            end
        end

        if not cursorLocked or not targetPlayer or not targetPlayer.Character then return end
        local char = targetPlayer.Character
        if not isAlive(char) then cursorLocked = false; return end

        -- Orbit
        if v(AL .. "Orbit") then
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                local orbitR = v(AL .. "Orbit Radius") or 8
                local orbitS = (v(AL .. "Orbit Speed") or 10) * dt
                orbitAngle   = orbitAngle + orbitS
                local myHRP  = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                if myHRP then
                    local offset = Vector3.new(math.cos(orbitAngle) * orbitR, 0, math.sin(orbitAngle) * orbitR)
                    myHRP.CFrame = CFrame.new(root.Position + offset, root.Position)
                end
            end
        end

        -- Camera lock
        local lockPos = getLockPos(char)
        if lockPos then
            local smooth = (v(AL .. "Smoothness") or 0) / 100
            local cam    = workspace.CurrentCamera
            if smooth > 0 then
                cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, lockPos), 1 - smooth)
            else
                cam.CFrame = CFrame.new(cam.CFrame.Position, lockPos)
            end
        end

        -- Highlights
        if v(AL .. "Highlights") then
            if not lockedHL or not lockedHL.Parent then
                clearHighlights()
                local lc = colorFrom and colorFrom(v(AL .. "Locked Color")) or Color3.fromRGB(255,0,0)
                lockedHL = addHighlight(char, lc, lc)
            end
        else
            if lockedHL then pcall(function() lockedHL:Destroy() end); lockedHL = nil end
        end
    end))

    -- Toggle keybind
    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        local kCode = keyOf(v(AL .. "Toggle Key") or "C")
        if kCode and inp.KeyCode == kCode then
            if cursorLocked then
                cursorLocked = false; targetHead = nil; targetPlayer = nil
                clearHighlights()
            else
                local t = getClosestInFOV()
                if t then
                    targetPlayer = t
                    targetHead   = t.Character and (t.Character:FindFirstChild("Head") or t.Character:FindFirstChild("HumanoidRootPart"))
                    cursorLocked = targetHead ~= nil
                    if cursorLocked and v(AL .. "Highlights") then
                        local lc = colorFrom and colorFrom(v(AL .. "Locked Color")) or Color3.fromRGB(255,0,0)
                        lockedHL = addHighlight(t.Character, lc, lc)
                    end
                end
            end
        end
    end))

    track({ Disconnect = function()
        clearHighlights()
        if fovCircle then pcall(function() fovCircle:Remove() end) end
    end })

    -- ════════════════════════════════════════════════════════════════════════
    --  TRIGGERBOT
    -- ════════════════════════════════════════════════════════════════════════
    local mouse         = lp:GetMouse()
    local tbLastFire    = 0
    local tbActive      = false

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if not v(TB .. "Enable Hotkey") then return end
        local kCode = keyOf(v(TB .. "Trigger Key") or "Z")
        if kCode and inp.KeyCode == kCode then
            tbActive = not tbActive
        end
    end))

    track(RunService.Heartbeat:Connect(function()
        if not tbActive then return end
        local target = mouse.Target
        if not target then return end
        -- check it belongs to a living enemy
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character and target:IsDescendantOf(p.Character) then
                if isAlive(p.Character) and not isKOorGrabbed(p.Character) then
                    local now    = tick()
                    local delay  = (v(TB .. "Trigger Delay") or 100) / 1000
                    if now - tbLastFire < delay then return end
                    tbLastFire = now
                    local tool = lp.Character and lp.Character:FindFirstChildWhichIsA("Tool")
                    if tool then tool:Activate() end
                end
                return
            end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  HITBOX EXPANDER
    -- ════════════════════════════════════════════════════════════════════════
    local outlinePool = {}

    local function getOutline(part)
        local existing = part:FindFirstChild("_HBOutline")
        if existing then return existing end
        local sb = #outlinePool > 0 and table.remove(outlinePool) or Instance.new("SelectionBox")
        sb.Name = "_HBOutline"
        sb.LineThickness = 0.05
        sb.Adornee = part
        sb.Parent  = part
        return sb
    end

    local function releaseOutline(sb)
        sb.Adornee = nil; sb.Parent = nil
        table.insert(outlinePool, sb)
    end

    local hbLastUpdate = 0
    track(RunService.Heartbeat:Connect(function()
        local now = tick()
        if now - hbLastUpdate < 0.2 then return end
        hbLastUpdate = now

        local enabled = v(HB .. "Hitbox Expander")
        local sz      = v(HB .. "Hitbox Size") or 16
        local hbSize  = Vector3.new(sz, sz, sz)
        local hbTrans = (v(HB .. "Hitbox Transparency") or 80) / 100
        local otTrans = (v(HB .. "Outline Transparency") or 0) / 100
        local hbColor = colorFrom and colorFrom(v(HB .. "Hitbox Color")) or Color3.new(0,0,0)
        local otColor = colorFrom and colorFrom(v(HB .. "Outline Color")) or Color3.fromRGB(108,59,170)

        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            local char = p.Character
            if not char then continue end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hrp then continue end
            if not enabled then
                hrp.Size = Vector3.new(2, 2, 1)
                hrp.Transparency = 1
                local ob = hrp:FindFirstChild("_HBOutline")
                if ob then releaseOutline(ob) end
                continue
            end
            if isKOorGrabbed(char) then
                hrp.Size = Vector3.new(0,0,0); hrp.Transparency = 1
                local ob = hrp:FindFirstChild("_HBOutline")
                if ob then releaseOutline(ob) end
                continue
            end
            hrp.Size         = hbSize
            hrp.Transparency = hbTrans
            hrp.BrickColor   = BrickColor.new(hbColor)
            hrp.Material     = Enum.Material.Neon
            hrp.CanCollide   = false
            local ob = getOutline(hrp)
            ob.Color3       = otColor
            ob.Transparency = otTrans
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  RAPID FIRE
    -- ════════════════════════════════════════════════════════════════════════
    local rfActive = false
    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then rfActive = true end
    end))
    track(UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then rfActive = false end
    end))

    -- v1: 0.01s wait loop
    task.spawn(function()
        while task.wait(0.01) do
            if rfActive and v(RF .. "Rapid Fire v1") then
                local char = lp.Character
                local tool = char and char:FindFirstChildWhichIsA("Tool")
                if tool then tool:Activate() end
            end
        end
    end)

    -- v2: heartbeat loop
    track(RunService.Heartbeat:Connect(function()
        if rfActive and v(RF .. "Rapid Fire v2") then
            local char = lp.Character
            local tool = char and char:FindFirstChildWhichIsA("Tool")
            if tool then tool:Activate() end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  CHAMS ESP
    -- ════════════════════════════════════════════════════════════════════════
    local chamTable = {}

    local function createCham(p)
        if chamTable[p] then return end
        local char = p.Character
        if not char then return end
        local hl = Instance.new("Highlight")
        hl.Adornee = char
        local c = colorFrom and colorFrom(v(VS .. "Chams Color")) or Color3.fromRGB(255,0,0)
        hl.OutlineColor = c; hl.FillColor = c
        hl.FillTransparency = 0.5
        hl.Parent = char
        chamTable[p] = hl
    end

    local function removeCham(p)
        if chamTable[p] then
            pcall(function() chamTable[p]:Destroy() end)
            chamTable[p] = nil
        end
    end

    track(RunService.Heartbeat:Connect(function()
        if v(VS .. "Chams ESP") then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= lp then createCham(p) end
            end
        else
            for p in pairs(chamTable) do removeCham(p) end
        end
    end))
    track(Players.PlayerRemoving:Connect(removeCham))

    -- ════════════════════════════════════════════════════════════════════════
    --  NAME ESP
    -- ════════════════════════════════════════════════════════════════════════
    local nameTags = {}

    local function createNameTag(p)
        if nameTags[p] then return end
        local char = p.Character
        if not char then return end
        local head = char:FindFirstChild("Head")
        if not head then return end
        local bg = Instance.new("BillboardGui")
        bg.Name = "_NameESP"
        bg.Adornee = head
        bg.Size = UDim2.new(0, 100, 0, 30)
        bg.StudsOffset = Vector3.new(0, 2, 0)
        bg.AlwaysOnTop = true
        bg.ResetOnSpawn = false
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1,0,1,0)
        lbl.BackgroundTransparency = 1
        lbl.TextColor3 = Color3.fromRGB(255,255,255)
        lbl.TextStrokeTransparency = 0
        lbl.TextSize = 14
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = (v(VS .. "Name Display") == "DisplayName") and p.DisplayName or p.Name
        lbl.Parent = bg
        bg.Parent = head
        nameTags[p] = bg
    end

    local function removeNameTag(p)
        if nameTags[p] then
            pcall(function() nameTags[p]:Destroy() end)
            nameTags[p] = nil
        end
    end

    track(RunService.Heartbeat:Connect(function()
        if v(VS .. "Name ESP") then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= lp then createNameTag(p) end
            end
        else
            for p in pairs(nameTags) do removeNameTag(p) end
        end
    end))
    track(Players.PlayerRemoving:Connect(removeNameTag))

    -- ════════════════════════════════════════════════════════════════════════
    --  TRACERS
    -- ════════════════════════════════════════════════════════════════════════
    local tracerLines = {}
    local tracerPool  = {}

    local function getTracerLine()
        if #tracerPool > 0 then return table.remove(tracerPool) end
        local ok, ln = pcall(function()
            local l = Drawing.new("Line")
            l.Visible = false; l.Thickness = 1
            l.Color = Color3.fromRGB(255,255,255)
            return l
        end)
        return ok and ln or nil
    end

    local function getTracerOriginPt()
        local cam = workspace.CurrentCamera
        local vp  = cam.ViewportSize
        local origin = v(VS .. "Tracer Origin") or "Bottom"
        if v(VS .. "Mouse Follow Tracers") then
            return UserInputService:GetMouseLocation()
        end
        if origin == "Bottom"  then return Vector2.new(vp.X/2, vp.Y)  end
        if origin == "Top"     then return Vector2.new(vp.X/2, 0)      end
        if origin == "Mouse"   then return UserInputService:GetMouseLocation() end
        return Vector2.new(vp.X/2, vp.Y/2)
    end

    track(RunService.Heartbeat:Connect(function()
        local cam = workspace.CurrentCamera
        local enabled = v(VS .. "Tracers")
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            if enabled then
                local char = p.Character
                local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    if not tracerLines[p] then tracerLines[p] = getTracerLine() end
                    local ln = tracerLines[p]
                    if ln then
                        local sc, on = cam:WorldToViewportPoint(hrp.Position)
                        ln.Visible = on
                        if on then
                            ln.From = getTracerOriginPt()
                            ln.To   = Vector2.new(sc.X, sc.Y)
                        end
                    end
                end
            else
                if tracerLines[p] then
                    pcall(function() tracerLines[p].Visible = false end)
                    table.insert(tracerPool, tracerLines[p])
                    tracerLines[p] = nil
                end
            end
        end
    end))

    track({ Disconnect = function()
        for _, ln in pairs(tracerLines) do pcall(function() ln:Remove() end) end
        for _, ln in pairs(tracerPool)  do pcall(function() ln:Remove() end) end
    end })

    -- ════════════════════════════════════════════════════════════════════════
    --  CASH ESP
    -- ════════════════════════════════════════════════════════════════════════
    local cashHLs = {}
    track(RunService.Heartbeat:Connect(function()
        if not v(VS .. "Cash ESP") then
            for obj, hl in pairs(cashHLs) do pcall(function() hl:Destroy() end); cashHLs[obj] = nil end
            return
        end
        local ok, drops = pcall(function() return workspace.Ignored.Drop:GetChildren() end)
        if not ok then return end
        for _, obj in ipairs(drops) do
            if obj.Name == "MoneyDrop" and not cashHLs[obj] then
                local hl = Instance.new("Highlight")
                hl.Adornee = obj
                hl.FillColor = Color3.fromRGB(0,255,0)
                hl.OutlineColor = Color3.fromRGB(0,200,0)
                hl.FillTransparency = 0.5
                hl.Parent = obj
                cashHLs[obj] = hl
                obj.AncestryChanged:Connect(function()
                    if not obj.Parent then
                        pcall(function() hl:Destroy() end); cashHLs[obj] = nil
                    end
                end)
            end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  LOW GFX
    -- ════════════════════════════════════════════════════════════════════════
    local lowGfxApplied = false
    track(RunService.Heartbeat:Connect(function()
        if v(RD .. "Low GFX") and not lowGfxApplied then
            lowGfxApplied = true
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("SpecialMesh") or obj:IsA("Texture") or obj:IsA("Decal")
                or obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
                    pcall(function() obj.Enabled = false end)
                    pcall(function() obj.Transparency = 1 end)
                end
            end
        elseif not v(RD .. "Low GFX") then
            lowGfxApplied = false
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  LIGHTING TWEAKS (No Fog / Fullbright / Ambience)
    -- ════════════════════════════════════════════════════════════════════════
    local Lighting = game:GetService("Lighting")
    local origFogEnd  = Lighting.FogEnd
    local origBright  = Lighting.Brightness
    local origAmbient = Lighting.Ambient

    track(RunService.Heartbeat:Connect(function()
        if v(RD .. "No Fog")     then Lighting.FogEnd = 100000 else Lighting.FogEnd = origFogEnd end
        if v(RD .. "Fullbright") then Lighting.Brightness = 10; Lighting.Ambient = Color3.fromRGB(255,255,255)
        else
            if not v(RD .. "Ambience Tweaks") then
                Lighting.Brightness = origBright
                Lighting.Ambient    = origAmbient
            end
        end
        if v(RD .. "Ambience Tweaks") then
            Lighting.Brightness = v(RD .. "Brightness") or 1
            Lighting.FogEnd     = v(RD .. "Fog End") or 100000
            local tod = v(RD .. "Time of Day") or 1200
            Lighting.ClockTime  = tod / 100
            if colorFrom then
                Lighting.Ambient         = colorFrom(v(RD .. "Ambient Color"))         or Lighting.Ambient
                Lighting.OutdoorAmbient  = colorFrom(v(RD .. "Outdoor Ambient Color")) or Lighting.OutdoorAmbient
                Lighting.FogColor        = colorFrom(v(RD .. "Fog Color"))             or Lighting.FogColor
            end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  SPEED (CFrame)
    -- ════════════════════════════════════════════════════════════════════════
    local speedActive = false
    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if not v(SF .. "Speed Enabled") then return end
        local kCode = keyOf(v(SF .. "Speed Key") or "V")
        if kCode and inp.KeyCode == kCode then speedActive = not speedActive end
    end))
    track(RunService.Heartbeat:Connect(function(dt)
        if not speedActive or not v(SF .. "Speed Enabled") then return end
        local char = lp.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then return end
        local dir = hum.MoveDirection
        local amt = (v(SF .. "Speed Amount") or 150) * dt
        if dir.Magnitude > 0 then hrp.CFrame = hrp.CFrame + dir.Unit * amt end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  FLY (CFrame)
    -- ════════════════════════════════════════════════════════════════════════
    local flyActive = false
    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if not v(SF .. "Fly Enabled") then return end
        local kCode = keyOf(v(SF .. "Fly Key") or "B")
        if kCode and inp.KeyCode == kCode then flyActive = not flyActive end
    end))
    track(RunService.Heartbeat:Connect(function(dt)
        if not flyActive or not v(SF .. "Fly Enabled") then return end
        local char = lp.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then return end
        local vert = UserInputService:IsKeyDown(Enum.KeyCode.Space) and 1 or
                     UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and -1 or 0
        local dir  = (hum.MoveDirection + Vector3.new(0, vert, 0))
        local amt  = (v(SF .. "Fly Speed") or 250) * dt
        if dir.Magnitude > 0 then hrp.CFrame = hrp.CFrame + dir.Unit * amt end
        hrp.AssemblyLinearVelocity = Vector3.zero
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  NOCLIP
    -- ════════════════════════════════════════════════════════════════════════
    local noclipActive = false
    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if not v(SF .. "Noclip Enabled") then return end
        local kCode = keyOf(v(SF .. "Noclip Key") or "N")
        if kCode and inp.KeyCode == kCode then noclipActive = not noclipActive end
    end))
    track(RunService.Heartbeat:Connect(function()
        if not noclipActive or not v(SF .. "Noclip Enabled") then return end
        local char = lp.Character
        if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  ANTI SLOW
    -- ════════════════════════════════════════════════════════════════════════
    track(RunService.RenderStepped:Connect(function()
        if not v(SF .. "Anti Slow") then return end
        local char = lp.Character
        if not char then return end
        local be = char:FindFirstChild("BodyEffects")
        if not be then return end
        local mv = be:FindFirstChild("Movement")
        if mv then
            for _, child in ipairs(mv:GetChildren()) do
                if child.Name == "NoWalkSpeed" or child.Name == "ReduceWalk" or child.Name == "NoJumping" then
                    child:Destroy()
                end
            end
        end
        local reload = be:FindFirstChild("Reload")
        if reload and reload.Value == true then reload.Value = false end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  AUTO STOMP
    -- ════════════════════════════════════════════════════════════════════════
    local stompLooping = false
    local stompLast    = 0
    local MainEvent    = ReplicatedStorage:FindFirstChild("MainEvent")

    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if not v(ST .. "Auto Stomp") then return end
        local kCode = keyOf(v(ST .. "Stomp Key") or "F")
        if kCode and inp.KeyCode == kCode then stompLooping = not stompLooping end
    end))

    track(RunService.Heartbeat:Connect(function()
        if not stompLooping or not v(ST .. "Auto Stomp") then return end
        local interval = (v(ST .. "Stomp Interval") or 100) / 1000
        local now = tick()
        if now - stompLast < interval then return end
        stompLast = now
        if MainEvent then pcall(function() MainEvent:FireServer("Stomp") end) end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  TP STOMP
    -- ════════════════════════════════════════════════════════════════════════
    track(UserInputService.InputBegan:Connect(function(inp, gpe)
        if gpe then return end
        if not v(ST .. "Tp Stomp") then return end
        local kCode = keyOf(v(ST .. "Tp Stomp Key") or "G")
        if not (kCode and inp.KeyCode == kCode) then return end
        -- Find closest KO'd player and TP to them
        local myChar = lp.Character
        local myHRP  = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myHRP then return end
        local best, bd = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p == lp then continue end
            local char = p.Character
            if not char then continue end
            local be = char:FindFirstChild("BodyEffects")
            local ko = be and (be:FindFirstChild("K.O") or be:FindFirstChild("KO"))
            if not (ko and ko.Value) then continue end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hrp then continue end
            local d = (hrp.Position - myHRP.Position).Magnitude
            if d < bd then best = hrp; bd = d end
        end
        if best then
            myHRP.CFrame = CFrame.new(best.Position + Vector3.new(0, 2.5, 0))
            task.wait(0.05)
            if MainEvent then pcall(function() MainEvent:FireServer("Stomp") end) end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  ANTI STOMP
    -- ════════════════════════════════════════════════════════════════════════
    track(RunService.Heartbeat:Connect(function()
        if not v(ST .. "Anti Stomp") then return end
        local char = lp.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        if isKOorGrabbed(char) then
            hum.Health = 0 -- force reset to avoid stomp window
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  NO SEATS
    -- ════════════════════════════════════════════════════════════════════════
    track(RunService.Heartbeat:Connect(function()
        local enabled = v(MS .. "No Seats")
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("Seat") then obj.Disabled = enabled == true end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  SPIN BOT
    -- ════════════════════════════════════════════════════════════════════════
    local spinVelocity = nil
    track(RunService.Heartbeat:Connect(function()
        local char = lp.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then return end

        if v(MS .. "Spin Bot") then
            if not spinVelocity or not spinVelocity.Parent then
                spinVelocity = Instance.new("AngularVelocity")
                spinVelocity.Attachment0 = hrp:FindFirstChild("RootAttachment")
                spinVelocity.MaxTorque   = math.huge
                spinVelocity.Name        = "_SpinBot"
                spinVelocity.Parent      = hrp
                hum.AutoRotate           = false
            end
            spinVelocity.AngularVelocity = Vector3.new(0, v(MS .. "Spin Speed") or 50, 0)
        else
            if spinVelocity then spinVelocity:Destroy(); spinVelocity = nil end
            if hum then hum.AutoRotate = true end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  INFINITE ZOOM
    -- ════════════════════════════════════════════════════════════════════════
    local origMaxZoom
    track(RunService.Heartbeat:Connect(function()
        local cam = workspace.CurrentCamera
        if v(MS .. "Infinite Zoom") then
            if not origMaxZoom then origMaxZoom = lp.CameraMaxZoomDistance end
            lp.CameraMaxZoomDistance = 9999
        else
            if origMaxZoom then
                lp.CameraMaxZoomDistance = origMaxZoom
                origMaxZoom = nil
            end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  AVATAR FORCEFIELD
    -- ════════════════════════════════════════════════════════════════════════
    track(RunService.Heartbeat:Connect(function()
        local char = lp.Character
        if not char then return end
        local enabled = v(MS .. "Avatar Forcefield")
        local color   = colorFrom and colorFrom(v(MS .. "Forcefield Color")) or Color3.fromRGB(108,59,170)
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                if enabled then
                    p.Material = Enum.Material.ForceField
                    p.Color    = color
                else
                    p.Material = Enum.Material.SmoothPlastic
                end
            end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  AUTO DROP CASH
    -- ════════════════════════════════════════════════════════════════════════
    local dropLastFire = 0
    track(RunService.Heartbeat:Connect(function()
        if not v(MS .. "Auto Drop Cash") then return end
        local now = tick()
        if now - dropLastFire < 0.1 then return end
        dropLastFire = now
        local ok, moneyText = pcall(function()
            return lp.PlayerGui.MainScreenGui.MoneyText.Text
        end)
        if not ok then return end
        local num = tonumber((moneyText:match("%$(%d[%,%d]*)") or ""):gsub(",","")) or 0
        if num > 0 and MainEvent then
            pcall(function() MainEvent:FireServer("DropMoney", tostring(math.min(num, 15000))) end)
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  CASH AURA
    -- ════════════════════════════════════════════════════════════════════════
    local auraLast = 0
    track(RunService.Heartbeat:Connect(function()
        if not v(MS .. "Cash Aura") then return end
        local now = tick()
        if now - auraLast < 0.05 then return end
        auraLast = now
        local char = lp.Character
        if not char then return end
        local hrp  = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        if char:FindFirstChildOfClass("Tool") then return end -- don't collect while armed
        local range = v(MS .. "Aura Range") or 20
        local ok, drops = pcall(function() return workspace.Ignored.Drop:GetChildren() end)
        if not ok then return end
        for _, obj in ipairs(drops) do
            if obj.Name == "MoneyDrop" then
                local cd = obj:FindFirstChild("ClickDetector")
                if cd then
                    local pos = obj:IsA("BasePart") and obj.Position or
                                (obj.PrimaryPart and obj.PrimaryPart.Position)
                    if pos and (pos - hrp.Position).Magnitude <= range then
                        pcall(function() fireclickdetector(cd) end)
                    end
                end
            end
        end
    end))

    -- ════════════════════════════════════════════════════════════════════════
    --  AUTO RELOAD / SILENT RELOAD
    -- ════════════════════════════════════════════════════════════════════════
    local silentReloadConn = nil
    local function setupSilentReload(enabled)
        if silentReloadConn then silentReloadConn:Disconnect(); silentReloadConn = nil end
        if not enabled then return end
        local char = lp.Character
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        silentReloadConn = RunService.Heartbeat:Connect(function()
            for _, tr in ipairs(hum:GetPlayingAnimationTracks()) do
                if tr.Animation and tr.Animation.AnimationId == "rbxassetid://2877910736" then
                    tr:Stop()
                end
            end
        end)
    end

    track(RunService.Heartbeat:Connect(function()
        if v(MS .. "Auto Reload") then
            local char = lp.Character
            local tool = char and char:FindFirstChildWhichIsA("Tool")
            if tool then
                local ammo = tool:FindFirstChild("Ammo")
                if ammo and ammo.Value <= 0 and MainEvent then
                    pcall(function() MainEvent:FireServer("Reload", tool) end)
                end
            end
        end
        if v(MS .. "Silent Reload") ~= (silentReloadConn ~= nil) then
            setupSilentReload(v(MS .. "Silent Reload") == true)
        end
    end))

    track({ Disconnect = function()
        if silentReloadConn then silentReloadConn:Disconnect() end
    end })

    -- ════════════════════════════════════════════════════════════════════════
    --  FORCE RESET (button wired via PAGES B row)
    -- ════════════════════════════════════════════════════════════════════════
    -- Button callbacks in EXORA are set via the row's fn field — handled in
    -- the pages table above by the placeholder functions; here we can't wire
    -- them after the fact through Values, so we patch via track + a monitor.
    -- Simpler approach: watch for a toggle/button sentinel value.
    -- EXORA B rows fire fn() directly — the fn is defined inline in PAGES.
    -- We override the stubs here by replacing them (EXORA allows it via ctx).
    if ctx.setButtonCallback then
        ctx.setButtonCallback("Misc/MS/Force Reset", function()
            local char = lp.Character
            local hum  = char and char:FindFirstChildOfClass("Humanoid")
            if hum then hum.Health = 0 end
        end)

        ctx.setButtonCallback("Misc/MS/Chat Spy", function()
            -- lightweight chat spy: hook all players' Chatted
            local spy = game:GetService("StarterGui")
            for _, p in ipairs(Players:GetPlayers()) do
                p.Chatted:Connect(function(msg)
                    local PrivProps = {
                        Color = Color3.fromRGB(120,81,169),
                        Font = Enum.Font.SourceSansBold,
                        TextSize = 18,
                        Text = "[SPY] [" .. p.Name .. "]: " .. msg,
                    }
                    pcall(function() spy:SetCore("ChatMakeSystemMessage", PrivProps) end)
                end)
            end
            Players.PlayerAdded:Connect(function(p)
                p.Chatted:Connect(function(msg)
                    pcall(function()
                        game:GetService("StarterGui"):SetCore("ChatMakeSystemMessage", {
                            Color = Color3.fromRGB(120,81,169),
                            Font = Enum.Font.SourceSansBold,
                            TextSize = 18,
                            Text = "[SPY] [" .. p.Name .. "]: " .. msg,
                        })
                    end)
                end)
            end)
        end)

        ctx.setButtonCallback("Misc/CD/Redeem All Codes", function()
            local codes = {
                "SHRIMP","VIP","2025","DACARNIVAL","RUBY",
                "THANKSGIVING24","HALLOWEEN2024","pumpkins2023",
                "TRADEME!","Beary","ShortCake","DAUP",
            }
            local rs   = game:GetService("ReplicatedStorage")
            local event = rs:FindFirstChild("MainEvent")
            if not event then return end
            for _, code in ipairs(codes) do
                pcall(function() event:FireServer("RedeemCode", code) end)
                task.wait(0.3)
            end
        end)
    end

    -- ════════════════════════════════════════════════════════════════════════
    --  AUTO BUY (shop teleport)
    -- ════════════════════════════════════════════════════════════════════════
    local SHOP_LOCS = {
        ["[AK47]"]                 = { loc = Vector3.new(-587.529,5.395,-753.718),    cd = "[AK47] - $2459" },
        ["[AK47 Ammo]"]            = { loc = Vector3.new(-584.029,5.393,-755.418),    cd = "90 [AK47 Ammo] - $87" },
        ["[AUG]"]                  = { loc = Vector3.new(-273.048,49.363,-213.312),   cd = "[AUG] - $2131" },
        ["[AUG Ammo]"]             = { loc = Vector3.new(-278.033,49.365,-213.394),   cd = "90 [AUG Ammo] - $87" },
        ["[AR]"]                   = { loc = Vector3.new(-591.824,5.46,-744.732),     cd = "[AR] - $1200" },
        ["[AR Ammo]"]              = { loc = Vector3.new(-592.224,5.456,-751.532),    cd = "60 [AR Ammo] - $95" },
        ["[Chicken]"]              = { loc = Vector3.new(300.773,49.883,-627.567),    cd = "[Chicken] - $8" },
        ["[Double-Barrel SG]"]     = { loc = Vector3.new(19.881,28.976,-837.246),     cd = "[Double-Barrel SG] - $1475" },
        ["[Double-Barrel SG Ammo]"]= { loc = Vector3.new(19.925,28.976,-831.337),    cd = "18 [Double-Barrel SG Ammo] - $55" },
        ["[Drum-Shotgun]"]         = { loc = Vector3.new(-1193.09,25.48,-518.45),     cd = "[Drum-Shotgun] - $1202" },
        ["[Drum-Shotgun Ammo]"]    = { loc = Vector3.new(-1193.52,25.48,-530.23),     cd = "18 [Drum-Shotgun Ammo] - $71" },
        ["[DrumGun]"]              = { loc = Vector3.new(-1177.78,25.58,-530.26),     cd = "[DrumGun] - $3278" },
        ["[DrumGun Ammo]"]         = { loc = Vector3.new(-1186.83,25.58,-529.87),     cd = "100 [DrumGun Ammo] - $219" },
        ["[Glock]"]                = { loc = Vector3.new(498.978,45.109,-629.531),    cd = "[Glock] - $546" },
        ["[Glock Ammo]"]           = { loc = Vector3.new(501.278,45.108,-626.031),    cd = "25 [Glock Ammo] - $66" },
        ["[LMG]"]                  = { loc = Vector3.new(-620.882,20.3,-305.339),     cd = "[LMG] - $4098" },
        ["[LMG Ammo]"]             = { loc = Vector3.new(-616.182,20.3,-305.339),     cd = "200 [LMG Ammo] - $328" },
        ["[P90]"]                  = { loc = Vector3.new(463.777,45.132,-619.13),     cd = "[P90] - $1093" },
        ["[P90 Ammo]"]             = { loc = Vector3.new(462.977,45.133,-624.531),    cd = "120 [P90 Ammo] - $66" },
        ["[RPG]"]                  = { loc = Vector3.new(113.625,-29.649,-267.469),   cd = "[RPG] - $21855" },
        ["[RPG Ammo]"]             = { loc = Vector3.new(118.665,-29.65,-267.47),     cd = "5 [RPG Ammo] - $1093" },
        ["[Revolver]"]             = { loc = Vector3.new(-642.21,18.85,-119.635),     cd = "[Revolver] - $1421" },
        ["[Revolver Ammo]"]        = { loc = Vector3.new(-635.77,18.856,-119.345),    cd = "12 [Revolver Ammo] - $82" },
        ["[Rifle]"]                = { loc = Vector3.new(-259.658,49.363,-213.512),   cd = "[Rifle] - $1694" },
        ["[Rifle Ammo]"]           = { loc = Vector3.new(-255.258,49.363,-213.482),   cd = "5 [Rifle Ammo] - $273" },
        ["[Silencer]"]             = { loc = Vector3.new(-579.524,5.454,-753.032),    cd = "[Silencer] - $601" },
        ["[Silencer Ammo]"]        = { loc = Vector3.new(-575.024,5.452,-754.732),    cd = "25 [Silencer Ammo] - $55" },
        ["[SilencerAR]"]           = { loc = Vector3.new(490.477,45.116,-633.831),    cd = "[SilencerAR] - $1366" },
        ["[SilencerAR Ammo]"]      = { loc = Vector3.new(497.277,45.111,-634.231),    cd = "120 [SilencerAR Ammo] - $82" },
        ["[Shotgun]"]              = { loc = Vector3.new(-578.624,5.472,-725.132),    cd = "[Shotgun] - $1366" },
        ["[Shotgun Ammo]"]         = { loc = Vector3.new(-578.424,5.457,-747.132),    cd = "20 [Shotgun Ammo] - $66" },
        ["[SMG]"]                  = { loc = Vector3.new(-577.123,5.477,-718.031),    cd = "[SMG] - $820" },
        ["[SMG Ammo]"]             = { loc = Vector3.new(-582.523,5.478,-717.231),    cd = "80 [SMG Ammo] - $66" },
        ["[TacticalShotgun]"]      = { loc = Vector3.new(470.878,45.127,-620.631),    cd = "[TacticalShotgun] - $1912" },
        ["[TacticalShotgun Ammo]"] = { loc = Vector3.new(492.878,45.113,-620.431),    cd = "20 [TacticalShotgun Ammo] - $66" },
        ["[Taser]"]                = { loc = Vector3.new(-270.892,18.9,-102.716),     cd = "[Taser] - $1093" },
        ["[Armor]"]                = { loc = Vector3.new(-257.108,18.9,-83.164),      cd = "[High-Medium Armor] - $3278" },
        ["[Fire Armor]"]           = { loc = Vector3.new(-1176.59,28.605,-478.91),    cd = "[Fire Armor] - $2623" },
        ["[Grenade]"]              = { loc = Vector3.new(108.825,-29.65,-267.509),    cd = "[Grenade] - $765" },
    }

    local TELEPORT_LOCS = {
        Bank        = CFrame.new(-442, 39, -284),
        Police      = CFrame.new(-270, 19, -104),
        Hospital    = CFrame.new(500, 45, -630),
        Prison      = CFrame.new(-580, 5, -750),
        ["Gun Store"]  = CFrame.new(-590, 5, -740),
        ["Burger King"] = CFrame.new(300, 49, -627),
        ["Gas Station"] = CFrame.new(460, 45, -625),
        Apartment   = CFrame.new(-640, 19, -120),
        Suburbs     = CFrame.new(-270, 49, -215),
        City        = CFrame.new(115, -30, -268),
    }

    if ctx.setButtonCallback then
        ctx.setButtonCallback("Teleport/SH/Auto Buy", function()
            local item     = v(SH .. "Item")
            local shopData = item and SHOP_LOCS[item]
            if not shopData then return end
            local char   = lp.Character
            local hrp    = char and char:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            local origCF = hrp.CFrame
            hrp.CFrame = CFrame.new(shopData.loc)
            task.wait(0.35)
            for _, part in ipairs(workspace:GetDescendants()) do
                if part:IsA("ClickDetector") and part.Parent and part.Parent.Name == shopData.cd then
                    pcall(function() fireclickdetector(part) end)
                    break
                end
            end
            task.wait(0.5)
            hrp.CFrame = origCF
        end)

        for name, cf in pairs(TELEPORT_LOCS) do
            local n = name -- capture
            ctx.setButtonCallback("Teleport/LOC/" .. n, function()
                local char = lp.Character
                local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                if hrp then hrp.CFrame = cf end
            end)
        end
    end
end

-- ---------------------------------------------------------------- loader + start

local L = EXORA.Loader.new({ title = "da hood", minTime = 2.5 })
local steps = {
    { "Checking executor", function()
        return "Executor: " .. (identifyexecutor and identifyexecutor() or "unknown")
    end, 0.5 },
    { "Loading features...", nil, 0.4 },
}
if L:Run(steps, 0, 28) then
    EXORA.Start(L, { id = "dahood", pages = PAGES, features = features })
end
