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
            S("FOV",        250, 50, 600, " px"),
            S("Prediction", 0.14, 0, 0.5, ""),
        }, right = {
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

    -- helpers to read config from EXORA Values
    local P = "Aim/SA/"
    local function enabled()    return Values[P .. "Silent Aim Enabled"] end
    local function teamcheck()  return Values[P .. "Team Check"] end
    local function fov()        return Values[P .. "FOV"] or 250 end
    local function prediction() return Values[P .. "Prediction"] or 0.14 end

    -- ── targeting ──────────────────────────────────────────────────────

    local target_pos  = Vector3.zero
    local target_part = nil
    local target_char = nil
    local targeting   = false

    local function isAlive(char)
        local h = char and char:FindFirstChildOfClass("Humanoid")
        return h and h.Health > 0
    end

    local function getTarget()
        local cam    = workspace.CurrentCamera
        local vp     = cam.ViewportSize
        local center = Vector2.new(vp.X / 2, vp.Y / 2)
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
            local d = (Vector2.new(sc.X, sc.Y) - center).Magnitude
            if d < fov() and d < bd then best = p; bd = d end
        end
        return best
    end

    -- ── FOV circle ─────────────────────────────────────────────────────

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
        local cam    = workspace.CurrentCamera
        local vp     = cam.ViewportSize
        local center = Vector2.new(vp.X / 2, vp.Y / 2)
        if circle then
            circle.Position = center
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
            local part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
            local root = char:FindFirstChild("HumanoidRootPart")
            if part then
                local vel   = root and root.AssemblyLinearVelocity or Vector3.zero
                target_pos  = part.Position + vel * prediction()
                target_part = part
                target_char = char
                targeting   = true
                if circle then circle.Color = Color3.fromRGB(255, 80, 80) end
                return
            end
        end
        targeting = false; target_char = nil
        if circle then circle.Color = Color3.fromRGB(120, 120, 120) end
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

            -- sniff MousePos remote on first fire
            if typeof(args[1]) == "string" and typeof(args[2]) == "Vector3" and not mouse_remote then
                mouse_remote = self; mouse_arg = args[1]
            end

            if enabled() and targeting then
                local origin = workspace.CurrentCamera.CFrame.Position
                local dir    = (target_pos - origin).Unit

                -- ShootGun bullet-table variant (shotgun / multi-pellet)
                if args[1] == "ShootGun" and type(args[4]) == "table" then
                    for _, b in ipairs(args[4]) do
                        if type(b) == "table" then
                            b.Result1 = target_pos; b.Result2 = target_part; b.Result3 = -dir
                            if b.AimPosition ~= nil then b.AimPosition = target_pos end
                            break
                        end
                    end
                    return old_nc(self, table.unpack(args, 1, args.n))
                end

                -- ShootGun single-shot Vector3 variant
                if args[1] == "ShootGun" and typeof(args[5]) == "Vector3" then
                    args[5] = target_pos; args[6] = target_part; args[7] = -dir
                    return old_nc(self, table.unpack(args, 1, args.n))
                end

                -- backdoor variant
                if args[1] == "backdoor" and typeof(args[5]) == "Vector3" then
                    args[5] = target_pos; args[6] = target_part; args[7] = -dir
                    return old_nc(self, table.unpack(args, 1, args.n))
                end
            end
        end
        return old_nc(self, ...)
    end)
    setreadonly(mt, true)

    -- restore hooks and circle on EXORA unload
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
