--==============================================================================
-- EXORA overlays: the watermark and the keybinds window, shown in EVERY game.
--   Loaded by main.lua right after the game's own features (see EXORA.Start). The keybinds list is built from the menu's key rows by
--   default; a game script can hand over a richer one with ENV.EXORA._kb = { entries = fn, down = fn, icon = {}, group = {}, groups = {} }.
--==============================================================================
local ENV = (getgenv and getgenv()) or _G

return function(ctx)
local Values, track, getAnimOn = ctx.Values, ctx.track, ctx.getAnimOn
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
-- ===================== watermark (glass pill, iridescent rim, FPS graph, movable) =====================
;(function()
    local OV = ENV.EXORA_OV
    if not OV then return end
    local lp = game:GetService("Players").LocalPlayer
    local Stats = game:GetService("Stats")
    local new = OV.new
    -- fixed size (updated only when the set of fields really changes), so a docked / centred watermark never wobbles
    local fr, st = OV.glass("Frame", { Size = UDim2.fromOffset(420, 32), Visible = false }, OV.gui, 10)
    OV.iridescent(st, 40, 0)
    new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, fr)
    local wmLayout = new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder }, fr)
    local wmW = 420
    local order = 0
    local function nextOrder() order = order + 1; return order end
    local function sep()
        local s = new("Frame", { Size = UDim2.fromOffset(1, 13), LayoutOrder = nextOrder() }, fr)
        OV.reg(s, "BackgroundColor3", "divider"); OV.reg(s, "BackgroundTransparency", "dividerT")
        return s
    end

    -- brand: logo + gradient name
    -- the same logo + wordmark as the menu header (same asset, same colour token, same weight)
    -- the logo pulses / sways inside a fixed-size holder, so it can never push the text next to it around (like in the menu header)
    local logoBox = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 22), LayoutOrder = nextOrder() }, fr)
    local logo = OV.icon(logoBox, "exora", 19, "text"); logo.Position = UDim2.fromScale(0.5, 0.5)
    local brand = OV.lbl(fr, 16, "text", Enum.FontWeight.ExtraBold, { LayoutOrder = nextOrder(), Text = "exora" })
    local sep1 = sep()

    -- player
    local who = OV.lbl(fr, 12, "text", Enum.FontWeight.Medium, { LayoutOrder = nextOrder() })
    local sep2 = sep()

    -- fps: dot + number + tiny frame-rate graph
    local fpsBox = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = nextOrder() }, fr)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, fpsBox)
    local fdot = new("Frame", { Size = UDim2.fromOffset(6, 6), LayoutOrder = 1 }, fpsBox); OV.corner(fdot); OV.reg(fdot, "BackgroundColor3", "purple")
    -- fixed-width fields: the pill keeps the same width whatever the numbers are, so a docked / centred watermark never shifts
    local fpsL = OV.lbl(fpsBox, 12, "text", Enum.FontWeight.Medium, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.None, Size = UDim2.fromOffset(46, 14) })
    local graph = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(38, 14), LayoutOrder = 3 }, fpsBox)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Bottom,
        Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, graph)
    local bars = {}
    for i = 1, 12 do
        local b = new("Frame", { Size = UDim2.fromOffset(2, 3), LayoutOrder = i }, graph)
        OV.corner(b, 1); OV.reg(b, "BackgroundColor3", "purple"); bars[i] = b
    end
    local sep3 = sep()

    -- ping
    local pingBox = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = nextOrder() }, fr)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, pingBox)
    local pdot = new("Frame", { Size = UDim2.fromOffset(6, 6), LayoutOrder = 1 }, pingBox); OV.corner(pdot); OV.reg(pdot, "BackgroundColor3", "purple")
    local pingL = OV.lbl(pingBox, 12, "text", Enum.FontWeight.Medium, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.None, Size = UDim2.fromOffset(42, 14) })
    local sep4 = sep()

    -- clock
    local clockL = OV.lbl(fr, 12, "sub", Enum.FontWeight.Medium, { LayoutOrder = nextOrder(), AutomaticSize = Enum.AutomaticSize.None, Size = UDim2.fromOffset(34, 14) })
    local grip = OV.gripBtn(fr); grip.LayoutOrder = nextOrder()
    -- only the dots move it; drop it on a zone around the menu (or pick one in Settings -> Config) to attach it to the menu
    local dw = OV.drag(fr, grip, "Watermark", grip, { zones = { "top_left", "top", "top_right", "bottom_left", "bottom", "bottom_right" },
        dockKey = "Settings/Config/Watermark Dock", defDock = "Free" })

    -- the brand animates exactly like the menu's own header logo: the same sway (+-12 deg / 6 s), the same soft pulse (+-4% / 3 s)
    -- and the same light sweep over "exora" (copied from the menu's Heartbeat, so the two stay in step)
    local lscale = new("UIScale", { Scale = 1 }, logo)
    local shine = new("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.42, Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(190, 160, 255)), ColorSequenceKeypoint.new(0.58, Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)) }), Rotation = 20, Offset = Vector2.new(-1, 0) }, brand)
    track(RunService.RenderStepped:Connect(function()
        if not fr.Visible then return end
        local t = os.clock()
        if getAnimOn() then
            logo.Rotation = 12 * math.sin(t * math.pi * 2 / 6)
            lscale.Scale = 1 + 0.04 * math.sin(t * math.pi * 2 / 3)
            local ph = (t % 3) / 1.2
            shine.Offset = Vector2.new(ph <= 1 and (-1 + 2 * ph) or 1, 0)
        else
            logo.Rotation = 0; lscale.Scale = 1; shine.Offset = Vector2.new(1, 0)
        end
    end))

    local hist, frames, acc = {}, 0, 0
    track(RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1; acc = acc + dt
        if acc < 0.5 then return end
        local f = math.floor(frames / acc + 0.5); frames, acc = 0, 0
        if not Values["Settings/Config/Show Watermark"] then fr.Visible = false; return end
        local V = Values
        local ping = 0
        pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)

        local showWho, showFps, showPing, showTime, showGraph = V["Settings/Config/Watermark Player"] ~= false, V["Settings/Config/Watermark FPS"] ~= false,
            V["Settings/Config/Watermark Ping"] ~= false, V["Settings/Config/Watermark Time"] ~= false, V["Settings/Config/Watermark Graph"] ~= false
        -- your own text wins; empty = your display name (or "streamer" in Streamer Mode)
        local custom = V["Settings/Config/Watermark Text"]
        who.Text = (custom and custom ~= "") and custom or (V["Settings/Config/Streamer Mode"] and "streamer" or lp.DisplayName)
        who.Visible, sep1.Visible = showWho, showWho
        fpsBox.Visible, sep2.Visible = showFps, showFps
        fpsL.Text = f .. " fps"
        graph.Visible = showGraph
        hist[#hist + 1] = f
        if #hist > 12 then table.remove(hist, 1) end
        if showGraph then
            local mx = 60
            for _, v in ipairs(hist) do if v > mx then mx = v end end
            for i = 1, 12 do
                local v = hist[#hist - 12 + i]
                bars[i].Size = UDim2.fromOffset(2, v and math.clamp(math.floor(v / mx * 14), 2, 14) or 2)
                bars[i].Visible = v ~= nil
            end
        end
        pingBox.Visible, sep3.Visible = showPing, showPing
        pingL.Text = ping .. " ms"
        clockL.Visible, sep4.Visible = showTime, showTime
        clockL.Text = os.date("%H:%M")
        local need = wmLayout.AbsoluteContentSize.X + 24
        if need > 60 and math.abs(need - wmW) >= 3 then wmW = need; fr.Size = UDim2.fromOffset(wmW, 32) end
        fr.Visible = true
    end))
    -- position every frame (the text above only refreshes twice a second): a watermark docked to the menu follows it with no lag
    track(RunService.RenderStepped:Connect(function()
        if fr.Visible then OV.at(dw, workspace.CurrentCamera.ViewportSize.X / 2 - fr.AbsoluteSize.X / 2, 14) end
    end))
end)()

-- ===================== Keybinds window (glass, grouped, live: keys press down when you press them) =====================
;(function()
    local OV = ENV.EXORA_OV
    if not OV then return end
    local new, reg, corner, tw = OV.new, OV.reg, OV.corner, OV.tw
    local WIDTH = 252
    local PURPLE = Color3.fromRGB(166, 118, 255)

    -- ---- the panel: glass + iridescent rim + a soft lilac glow from the top edge ----
    -- host = the thing that moves; it holds the detailed face and the minimal face (only one is visible)
    local host = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Visible = false }, OV.gui)
    local win, wst = OV.glass("Frame", { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(WIDTH, 0), Visible = false }, host, 18)
    OV.iridescent(wst, 20, 0)
    local glow = new("Frame", { Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = Color3.fromRGB(166, 118, 255), BackgroundTransparency = 0.8, ZIndex = 0 }, win)
    corner(glow, 18)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 1) }) }, glow)
    local content = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), ZIndex = 2 }, win)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 11) }, content)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, content)

    -- ---- header: animated logo (same sway as the menu's), title, counter, grip ----
    local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 0 }, content)
    local logoBox = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(2, 4) }, head)
    local logo = OV.icon(logoBox, "exora", 18, "text"); logo.Position = UDim2.fromScale(0.5, 0.5)
    local lscale = new("UIScale", { Scale = 1 }, logo)
    OV.lbl(head, 14, "text", Enum.FontWeight.ExtraBold, { Position = UDim2.fromOffset(30, 4), Text = "Keybinds" })
    local pill = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.5, 0), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Color3.fromRGB(166, 118, 255), BackgroundTransparency = 0.84 }, head)
    corner(pill); new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, pill)
    local pst = new("UIStroke", { Thickness = 1, Color = Color3.fromRGB(166, 118, 255), Transparency = 0.6 }, pill)
    local count = OV.lbl(pill, 10, "text", Enum.FontWeight.SemiBold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Text = "0" })
    local grip = OV.gripBtn(head); grip.AnchorPoint = Vector2.new(1, 0.5); grip.Position = UDim2.new(1, 2, 0.5, 0)
    local dw = OV.drag(host, grip, "Keybinds", grip)   -- only the dots move it

    -- ---- minimal face: a quiet little list - dot, name, key. Nothing else. ----
    local MW = 168
    local mwin, mst = OV.glass("Frame", { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(MW, 0), Visible = false }, host, 12)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 7) }, mwin)
    new("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, mwin)
    local mhead = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 0 }, mwin)
    OV.lbl(mhead, 9, "sub", Enum.FontWeight.Bold, { Position = UDim2.fromOffset(1, 3), Text = "KEYBINDS" })
    local mgrip = OV.gripBtn(mhead); mgrip.AnchorPoint = Vector2.new(1, 0.5); mgrip.Position = UDim2.new(1, 2, 0.5, 0)
    dw.attach(mgrip, mgrip)
    local mrows = {}
    local function getMRow(id)
        local m = mrows[id]
        if m then return m end
        local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), Visible = false }, mwin)
        local dot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 1, 0.5, 0), Size = UDim2.fromOffset(5, 5),
            BackgroundColor3 = OV.col("sub"), BackgroundTransparency = 0.45 }, f)
        corner(dot)
        local nm = OV.lbl(f, 11, "sub", Enum.FontWeight.Medium, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0) })
        local kf = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(28, 18) }, f)
        corner(kf, 6); reg(kf, "BackgroundColor3", "ctrl"); reg(kf, "BackgroundTransparency", "ctrlT")
        local ks = new("UIStroke", { Thickness = 1 }, kf); reg(ks, "Color", "ctrlStroke"); reg(ks, "Transparency", "ctrlStrokeT")
        local kt = OV.lbl(kf, 10, "text", Enum.FontWeight.SemiBold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center })
        m = { f = f, dot = dot, nm = nm, kf = kf, ks = ks, kt = kt, on = false, down = false, key = "", shown = false }
        -- theme-aware: re-evaluated when the theme wave reaches them, so the current state (on / off) survives a theme change
        reg(dot, "BackgroundColor3", function() return m.on and PURPLE or OV.col("sub") end)
        reg(dot, "BackgroundTransparency", function() return m.on and 0 or 0.45 end)
        reg(nm, "TextColor3", function() return m.on and OV.col("text") or OV.col("sub") end)
        mrows[id] = m
        return m
    end
    local hline = new("Frame", { Size = UDim2.new(1, 0, 0, 1), LayoutOrder = 1 }, content)
    OV.reg(hline, "BackgroundColor3", "divider"); OV.reg(hline, "BackgroundTransparency", "dividerT")
    new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.35), NumberSequenceKeypoint.new(0.5, 0),
        NumberSequenceKeypoint.new(0.85, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, hline)

    -- ---- data ----
    -- default list: every key row of the menu (+ the menu key). A game script can replace it with ENV.EXORA._kb = { entries, down, icon, group, groups }
    local MOUSE = { ["Mouse 1"] = Enum.UserInputType.MouseButton1, ["Mouse 2"] = Enum.UserInputType.MouseButton2, ["Mouse 3"] = Enum.UserInputType.MouseButton3 }
    local kcache = {}
    local function keyOf(n)
        local k = kcache[n]
        if k == nil then local ok, e = pcall(function() return Enum.KeyCode[n] end); k = ok and e or false; kcache[n] = k end
        return k
    end
    local function bound(n) return n ~= nil and n ~= "" and n ~= "None" and n ~= "Mouse 4" end   -- Roblox has no mouse-4 input
    local function isDown(n)
        if not bound(n) or UIS:GetFocusedTextBox() then return false end
        local m = MOUSE[n]
        if m then return UIS:IsMouseButtonPressed(m) end
        local k = keyOf(n)
        return k and UIS:IsKeyDown(k) or false
    end
    local MENU_KEY = "Settings/Interface/Menu Key"
    local GEN = { icon = { Menu = "gear" }, group = {}, down = isDown }
    -- the menu's key rows never change while it lives: they are worked out once (name, group, where the mode / the switch is kept)
    local keyRows, dup = {}, {}
    for _, s in ipairs(ctx.FLAT) do
        if s.t == "key" and s.key ~= MENU_KEY then
            local pg = ctx.PAGES[s.page]
            local id = (s.l:gsub(" Key$", ""))   -- "Fly Key" is listed as "Fly"
            if id == "" then id = s.l end
            if dup[id] then id = id .. " (" .. (pg and pg.name or "?") .. ")" end   -- two rows with the same label: the page tells them apart
            dup[(s.l:gsub(" Key$", ""))] = true
            GEN.icon[id] = pg and pg.icon or nil   -- the row carries its page's icon
            keyRows[#keyRows + 1] = { key = s.key, id = id, g = pg and pg.name or "Keys",
                modeKey = s.mode and (s.key:gsub("[^/]+$", s.mode.key)) or nil, modeDef = s.mode and s.mode.def or nil,
                switch = (s.key:gsub(" Key$", "")) }   -- "Fly Key" next to a "Fly" switch: the row lights up while that switch is on
        end
    end
    function GEN.entries()
        local V, list = Values, {}
        for _, r in ipairs(keyRows) do
            local k = V[r.key]
            -- a key whose feature has its own switch ("Fly" for "Fly Key") is only listed while that switch is on
            if bound(k) and (r.switch == r.key or V[r.switch] ~= false) then
                local hint = r.modeKey and tostring(V[r.modeKey] or r.modeDef or "hold"):lower() or "press"   -- a plain key row has no hold / toggle mode
                list[#list + 1] = { id = r.id, key = tostring(k), on = V[r.switch] == true, hint = hint, g = r.g }
            end
        end
        local mk = V[MENU_KEY]
        if bound(mk) then
            list[#list + 1] = { id = "Menu", key = tostring(mk), on = ENV.EXORA.IsVisible(), hint = tostring(V[MENU_KEY .. " Mode"] or "Toggle"):lower(), g = "System" }
        end
        return list
    end
    local function KB() return (ENV.EXORA and ENV.EXORA._kb) or GEN end
    local SHORT = { ["Mouse 1"] = "LMB", ["Mouse 2"] = "RMB", ["Mouse 3"] = "MMB", RightShift = "R Shift", LeftShift = "L Shift", RightControl = "R Ctrl",
        LeftControl = "L Ctrl", RightAlt = "R Alt", LeftAlt = "L Alt", Backspace = "Bksp", Return = "Enter", Escape = "Esc", Delete = "Del", Insert = "Ins",
        PageUp = "PgUp", PageDown = "PgDn", CapsLock = "Caps", Backquote = "`", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0" }

    -- ---- one row: icon tile | name + state | 3D keycap ----
    local rows, sections = {}, {}
    local function getSection(name)
        local s = sections[name]
        if s then return s end
        local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), Visible = false }, content)
        local l = OV.lbl(f, 9, "sub", Enum.FontWeight.Bold, { Position = UDim2.fromOffset(4, 3), Text = name:upper() })
        local ln = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 2), Size = UDim2.new(1, 0, 0, 1) }, f)
        OV.reg(ln, "BackgroundColor3", "divider"); OV.reg(ln, "BackgroundTransparency", "dividerT")
        new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.4), NumberSequenceKeypoint.new(1, 1) }) }, ln)
        l.ZIndex = 3
        s = { f = f }
        sections[name] = s
        return s
    end
    local function getRow(id)
        local r = rows[id]
        if r then return r end
        local card = new("Frame", { Size = UDim2.new(1, 0, 0, 38), Visible = false }, content)
        corner(card, 12); reg(card, "BackgroundColor3", "row"); reg(card, "BackgroundTransparency", "rowT")
        local cs = new("UIStroke", { Thickness = 1 }, card); reg(cs, "Color", "rowStroke"); reg(cs, "Transparency", "rowStrokeT")
        local scale = new("UIScale", { Scale = 1 }, card)
        local bar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = Color3.fromRGB(166, 118, 255), BackgroundTransparency = 1 }, card)
        corner(bar)
        local tile = new("Frame", { Position = UDim2.fromOffset(9, 7), Size = UDim2.fromOffset(24, 24) }, card)
        corner(tile, 8); reg(tile, "BackgroundColor3", "ctrl"); reg(tile, "BackgroundTransparency", "ctrlT")
        local ts = new("UIStroke", { Thickness = 1 }, tile); reg(ts, "Color", "ctrlStroke"); reg(ts, "Transparency", "ctrlStrokeT")
        local ic, prop = OV.icon(tile, (KB().icon or {})[id] or "logo", 12, "sub"); ic.Position = UDim2.fromScale(0.5, 0.5)
        local name = OV.lbl(card, 12, "text", Enum.FontWeight.SemiBold, { Position = UDim2.fromOffset(42, 5), Text = id })
        local hint = OV.lbl(card, 9, "sub", Enum.FontWeight.Medium, { Position = UDim2.fromOffset(42, 21) })
        -- keycap: a dark base slab and a lighter top face that sinks into it when the key is pressed
        local kc = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -9, 0.5, 0), Size = UDim2.fromOffset(34, 26), BackgroundTransparency = 1 }, card)
        local kbase = new("Frame", { Position = UDim2.fromOffset(0, 3), Size = UDim2.fromOffset(34, 22), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5 }, kc)
        corner(kbase, 7)
        local ktop = new("Frame", { Size = UDim2.fromOffset(34, 22) }, kc)
        corner(ktop, 7); reg(ktop, "BackgroundColor3", "ctrl"); reg(ktop, "BackgroundTransparency", "ctrlT")
        local ks = new("UIStroke", { Thickness = 1.2 }, ktop); reg(ks, "Color", "ctrlStroke"); reg(ks, "Transparency", "ctrlStrokeT")
        new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.35) }) }, ktop)
        local ktext = OV.lbl(ktop, 10, "text", Enum.FontWeight.Bold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center })
        r = { card = card, cs = cs, scale = scale, bar = bar, tile = tile, ts = ts, ic = ic, prop = prop, name = name, hint = hint,
            kc = kc, kbase = kbase, ktop = ktop, ks = ks, ktext = ktext, on = false, down = false, shown = false, key = "", phase = math.random() * 6 }
        reg(cs, "Color", function() return r.on and PURPLE or OV.col("rowStroke") end)
        reg(cs, "Transparency", function() return r.on and 0.38 or OV.col("rowStrokeT") end)
        reg(tile, "BackgroundColor3", function() return r.on and PURPLE or OV.col("ctrl") end)
        reg(tile, "BackgroundTransparency", function() return r.on and 0.72 or OV.col("ctrlT") end)
        reg(ts, "Color", function() return r.on and PURPLE or OV.col("ctrlStroke") end)
        reg(ts, "Transparency", function() return r.on and 0.38 or OV.col("ctrlStrokeT") end)
        reg(ic, prop, function() return r.on and PURPLE or OV.col("sub") end)
        reg(hint, "TextColor3", function() return r.on and PURPLE or OV.col("sub") end)
        rows[id] = r
        return r
    end

    local PURPLE = Color3.fromRGB(166, 118, 255)
    local function paintActive(r, on)
        r.on = on; r.onAt = os.clock()
        tw(r.cs, { Color = on and PURPLE or OV.col("rowStroke"), Transparency = on and 0.35 or OV.col("rowStrokeT") }, 0.22)
        tw(r.bar, { BackgroundTransparency = on and 0 or 1 }, 0.22)
        tw(r.tile, { BackgroundColor3 = on and PURPLE or OV.col("ctrl"), BackgroundTransparency = on and 0.72 or OV.col("ctrlT") }, 0.22)
        tw(r.ts, { Color = on and PURPLE or OV.col("ctrlStroke"), Transparency = on and 0.35 or OV.col("ctrlStrokeT") }, 0.22)
        tw(r.ic, { [r.prop] = on and PURPLE or OV.col("sub") }, 0.22)
        tw(r.hint, { TextColor3 = on and PURPLE or OV.col("sub") }, 0.22)
    end
    local function ripple(r)
        local c = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = PURPLE, BackgroundTransparency = 0.45, ZIndex = 0 }, r.kc)
        corner(c)
        local t = tw(c, { Size = UDim2.fromOffset(r.kc.Size.X.Offset + 34, 54), BackgroundTransparency = 1 }, 0.45)
        if t then t.Completed:Connect(function() c:Destroy() end) else c:Destroy() end
    end
    local function press(r, down)
        r.down = down
        tw(r.ktop, { Position = UDim2.fromOffset(0, down and 3 or 0), BackgroundColor3 = down and PURPLE or OV.col("ctrl"), BackgroundTransparency = down and 0.05 or OV.col("ctrlT") }, down and 0.05 or 0.14, Enum.EasingStyle.Quad)
        tw(r.ktext, { TextColor3 = down and Color3.new(1, 1, 1) or OV.col("text") }, 0.08)
        if down then ripple(r) end
    end

    local order = {}
    local acc = 0
    track(RunService.RenderStepped:Connect(function(dt)
        local t = os.clock()
        -- the header logo sways like the menu's
        if getAnimOn() then logo.Rotation = 12 * math.sin(t * math.pi * 2 / 6); lscale.Scale = 1 + 0.04 * math.sin(t * math.pi * 2 / 3) else logo.Rotation = 0; lscale.Scale = 1 end
        -- real key state, every frame: the keycap sinks while the key is held; active rows breathe softly
        local breathe = getAnimOn()
        for _, r in pairs(rows) do
            if r.shown and r.key ~= "" then
                local d = KB().down(r.key)
                if d ~= r.down then press(r, d) end
                if breathe and r.on and os.clock() - (r.onAt or 0) > 0.3 then
                    local s = math.sin(t * 2.2 + (r.phase or 0))
                    r.cs.Transparency = 0.38 + 0.14 * s
                    r.bar.BackgroundTransparency = 0.12 + 0.12 * s
                end
            end
        end
        -- minimal face: the key box lights up while the key is held
        for _, m in pairs(mrows) do
            if m.shown and m.key ~= "" then
                local d = KB().down(m.key)
                if d ~= m.down then
                    m.down = d
                    tw(m.kf, { BackgroundColor3 = d and PURPLE or OV.col("ctrl"), BackgroundTransparency = d and 0.1 or OV.col("ctrlT") }, 0.08)
                    tw(m.kt, { TextColor3 = d and Color3.new(1, 1, 1) or OV.col("text") }, 0.08)
                end
            end
        end
        acc = acc + dt
        if acc < 0.1 then return end
        acc = 0
        if Values["Settings/Overlay/Show Keybinds"] == false then host.Visible = false; return end
        host.Visible = true
        local minimal = Values["Settings/Overlay/Keybinds Style"] ~= "Detailed"
        win.Visible, mwin.Visible = not minimal, minimal
        OV.at(dw, workspace.CurrentCamera.ViewportSize.X - (minimal and MW or WIDTH) - 16, 345)
        local list = KB().entries()
        if minimal then
            local seenM, idxM = {}, 10
            for _, e in ipairs(list) do
                local m = getMRow(e.id)
                seenM[e.id] = true
                m.f.LayoutOrder = idxM; idxM = idxM + 1
                if not m.shown then m.shown = true; m.f.Visible = true end
                local ktxt = SHORT[e.key] or e.key
                if m.key ~= e.key then
                    m.key = e.key; m.kt.Text = ktxt
                    m.kf.Size = UDim2.fromOffset(math.max(28, OV.textW(ktxt, 10) + 16), 18)
                end
                if m.nm.Text ~= e.id then m.nm.Text = e.id end
                if e.on ~= m.on then
                    m.on = e.on
                    tw(m.dot, { BackgroundColor3 = e.on and PURPLE or OV.col("sub"), BackgroundTransparency = e.on and 0 or 0.45 }, 0.2)
                    tw(m.nm, { TextColor3 = e.on and OV.col("text") or OV.col("sub") }, 0.2)
                end
            end
            for id, m in pairs(mrows) do if not seenM[id] and m.shown then m.shown = false; m.f.Visible = false; m.key = "" end end
            return
        end
        count.Text = tostring(#list)
        local hints = Values["Settings/Overlay/Keybind Hints"] ~= false
        local byGroup, seen = {}, {}
        local kb = KB()
        local GROUP, derived, dseen = kb.group or {}, {}, {}
        for _, e in ipairs(list) do
            local g = e.g or GROUP[e.id] or "System"
            byGroup[g] = byGroup[g] or {}; table.insert(byGroup[g], e)
            if not dseen[g] then dseen[g] = true; derived[#derived + 1] = g end
        end
        for name, s in pairs(sections) do if not byGroup[name] then s.f.Visible = false end end   -- a group that has no keys any more
        local idx = 10
        for _, g in ipairs(kb.groups or derived) do
            local s = getSection(g)
            local es = byGroup[g]
            if es then
                s.f.Visible = true; s.f.LayoutOrder = idx; idx = idx + 1
                for _, e in ipairs(es) do
                    local r = getRow(e.id)
                    seen[e.id] = true
                    r.card.LayoutOrder = idx; idx = idx + 1
                    if not r.shown then
                        r.shown = true; r.card.Visible = true
                        r.scale.Scale = 0.9; tw(r.scale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
                    end
                    local ktxt = SHORT[e.key] or e.key
                    if r.key ~= e.key then
                        r.key = e.key
                        r.ktext.Text = ktxt
                        local w = math.max(34, OV.textW(ktxt, 10) + 22)
                        r.kc.Size = UDim2.fromOffset(w, 26); r.kbase.Size = UDim2.fromOffset(w, 22); r.ktop.Size = UDim2.fromOffset(w, 22)
                    end
                    local sub = e.on and (e.st or (e.hint == "toggle" and "on" or "active")) or (hints and e.hint or "")
                    if r.hint.Text ~= sub then r.hint.Text = sub end
                    if e.on ~= r.on then paintActive(r, e.on) end
                end
            else s.f.Visible = false end
        end
        for id, r in pairs(rows) do
            if not seen[id] and r.shown then r.shown = false; r.card.Visible = false; r.key = "" end
        end
    end))
end)()
end
