--==============================================================================
-- EXORA standalone loading-screen GUI. Same visual window as main.lua's Loader (loader window: logo, title, progress bar,
-- scrolling log lines), extracted so it can run on its own with no menu, no main.lua, and no game logic attached.
--
--   local Loader = loadstring(game:HttpGet(".../loader_gui.lua"))()
--   local L = Loader.new({ title = "exora", minTime = 4.4, hold = 0.4 })
--   L:Log("text" [, "info"|"ok"|"warn"|"err" [, percent [, holdSeconds]]])        -- one log line
--   L:Run({ { "Step text", function() ... end, holdSeconds }, ... }, fromPct, toPct)   -- steps with text + time
--   L:Progress(percent)  L:Status(text)  L:Fail(reason)  L:Finish()  L:Destroy()
--
-- This file only draws and animates the window; it calls nothing of its own (no bypass, no menu, no network fetch beyond
-- its own cached icons). Whatever runs during the loading steps is up to the caller's `steps` functions.
--==============================================================================
local ENV = (getgenv and getgenv()) or _G
local Loader = {}
Loader.__index = Loader

do
    local TweenService = game:GetService("TweenService")
    local RunService   = game:GetService("RunService")
    local Lighting     = game:GetService("Lighting")
    local CoreGui      = game:GetService("CoreGui")
    local C = Color3.fromRGB
    local PAL = {            -- same palette as the menu (dark theme)
        tint = C(7, 7, 8), tintT = 0.26, stroke = C(200, 175, 255),
        row = C(11, 12, 13), rowT = 0.1, rowStroke = C(190, 170, 255), rowStrokeT = 0.88,
        text = C(226, 225, 232), sub = C(130, 128, 140),
        purple = C(166, 118, 255), purpleHi = C(200, 175, 255), track = C(52, 51, 60),
        ok = C(190, 160, 255), warn = C(255, 205, 110), err = C(255, 110, 120),
    }
    local LEVEL_COLOR = { info = PAL.sub, ok = PAL.ok, warn = PAL.warn, err = PAL.err }

    local function make(class, props, parent)
        local o = Instance.new(class)
        if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
        if o:IsA("TextLabel") or o:IsA("TextButton") then o.Text = "" end
        for k, v in pairs(props or {}) do o[k] = v end
        o.Parent = parent
        return o
    end
    local function round(o, r) return make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
    local function font(o, weight)
        local ok = pcall(function() o.FontFace = Font.new("rbxasset://fonts/families/Roboto.json", weight or Enum.FontWeight.Medium) end)
        if not ok then o.Font = Enum.Font.GothamMedium end
    end
    local function cached(name)   -- images cached by the menu on a previous run
        local ok, res = pcall(function()
            local path = "EXORA/assets/" .. name .. ".png"
            if isfile and getcustomasset and isfile(path) and #readfile(path) > 60 then return getcustomasset(path) end
        end)
        return ok and res or nil
    end
    local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
    local function hex(c) return string.format("#%02x%02x%02x", c.R * 255, c.G * 255, c.B * 255) end

    function Loader.new(opts)
        opts = opts or {}
        if ENV.EXORA_UNLOAD then pcall(ENV.EXORA_UNLOAD) end                                   -- drop a previously loaded menu
        if ENV.EXORA_ACTIVE_LOADER then pcall(function() ENV.EXORA_ACTIVE_LOADER:Destroy() end) end
        local self = setmetatable({}, Loader)
        ENV.EXORA_ACTIVE_LOADER = self
        self.t0 = os.clock()
        self.minTime = opts.minTime or 4.4        -- the window stays at least this long (seconds)
        self.hold = opts.hold or 0.4              -- default pause between log lines (seconds)
        self.order, self.pct, self.closing, self.finished = 0, 0, false, false
        self.nextSlot = os.clock() + 0.35         -- first line waits for the open animation

        local IMG = { shadow = cached("shadow"), grain = cached("grain"), glow = cached("glow"), logo = cached("exora") or cached("logo") }
        local holder = CoreGui
        pcall(function() if gethui then holder = gethui() end end)
        -- NB: not named "EXORA_*": the menu removes such guis on start
        local gui = make("ScreenGui", { Name = "LoaderEXORA", ResetOnSpawn = false, IgnoreGuiInset = true,
            DisplayOrder = 9998, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, holder)
        local blur = make("BlurEffect", { Name = "LoaderBlur", Size = 0 }, Lighting)
        TweenService:Create(blur, TweenInfo.new(0.5, Enum.EasingStyle.Quint), { Size = 12 }):Play()

        local root = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(430, 280), BackgroundTransparency = 1, Rotation = -5 }, gui)
        local rootScale = make("UIScale", { Scale = 0.72 }, root)
        local shadow
        if IMG.shadow then
            shadow = make("ImageLabel", { BackgroundTransparency = 1, Image = IMG.shadow, ImageColor3 = Color3.new(0, 0, 0),
                ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(100, 100, 156, 156), ImageTransparency = 1,
                Size = UDim2.new(1, 128, 1, 128), Position = UDim2.fromOffset(-64, -52), ZIndex = 0 }, root)
        end
        local group = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 1 }, root)
        round(group, 22)
        local tint = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = PAL.tint, BackgroundTransparency = PAL.tintT, ZIndex = 2 }, group)
        make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(1, C(150, 150, 150)) }),
            Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) }), Rotation = 90 }, tint)
        if IMG.grain then
            make("ImageLabel", { BackgroundTransparency = 1, Image = IMG.grain, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(256, 256),
                Size = UDim2.fromScale(1, 1), ImageTransparency = 0.94, ZIndex = 3 }, group)
        end
        if IMG.glow then
            make("ImageLabel", { BackgroundTransparency = 1, Image = IMG.glow, AnchorPoint = Vector2.new(0.5, 1), Rotation = 180,
                Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0.55, 0, 0.3, 0), ImageTransparency = 0.93, ZIndex = 3 }, group)
            make("ImageLabel", { BackgroundTransparency = 1, Image = IMG.glow, AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0.9, 0), ImageTransparency = 0.93, ZIndex = 3 }, group)
        end
        local stroke = make("UIStroke", { Thickness = 1.2, Color = PAL.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, group)
        make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1)), Rotation = 45,
            Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.18, 0.86),
                NumberSequenceKeypoint.new(0.4, 0.95), NumberSequenceKeypoint.new(1, 0.97) }) }, stroke)

        local logo
        if IMG.logo then
            logo = make("ImageLabel", { BackgroundTransparency = 1, Image = IMG.logo, ImageColor3 = PAL.text, AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromOffset(34, 32), Size = UDim2.fromOffset(24, 24), ZIndex = 5 }, group)
        end
        local word = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(logo and 52 or 22, 17), Size = UDim2.fromOffset(160, 30),
            Text = opts.title or "exora", TextSize = 21, TextColor3 = PAL.text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 }, group)
        font(word, Enum.FontWeight.ExtraBold)
        local shine = make("UIGradient", { Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.42, Color3.new(1, 1, 1)),
            ColorSequenceKeypoint.new(0.5, C(190, 160, 255)), ColorSequenceKeypoint.new(0.58, Color3.new(1, 1, 1)),
            ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)) }), Rotation = 20, Offset = Vector2.new(-1, 0) }, word)

        local pctLabel = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 22),
            Size = UDim2.fromOffset(60, 20), Text = "0%", TextSize = 13, TextColor3 = PAL.sub, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 }, group)
        font(pctLabel, Enum.FontWeight.SemiBold)
        local status = make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 54), Size = UDim2.new(1, -44, 0, 16),
            Text = "Starting...", TextSize = 12, TextColor3 = PAL.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }, group)
        font(status, Enum.FontWeight.Medium)

        local track = make("Frame", { Position = UDim2.fromOffset(22, 78), Size = UDim2.new(1, -44, 0, 6), BackgroundColor3 = PAL.track, ZIndex = 5 }, group)
        round(track, 3)
        local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, track)
        round(fill, 3)
        make("UIGradient", { Color = ColorSequence.new(PAL.purple, PAL.purpleHi) }, fill)

        local logRow = make("Frame", { Position = UDim2.fromOffset(18, 96), Size = UDim2.new(1, -36, 1, -114), BackgroundColor3 = PAL.row,
            BackgroundTransparency = PAL.rowT, ClipsDescendants = true, ZIndex = 5 }, group)
        round(logRow, 9)
        make("UIStroke", { Color = PAL.rowStroke, Transparency = PAL.rowStrokeT, Thickness = 1 }, logRow)
        local logBox = make("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 2,
            ScrollBarImageColor3 = PAL.purple, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 6 }, logRow)
        make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }, logBox)
        make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, logBox)

        self.conn = RunService.Heartbeat:Connect(function()   -- logo sway + shimmer, like the menu header
            local now = os.clock()
            if logo then logo.Rotation = 12 * math.sin(now * math.pi * 2 / 6) end
            local ph = (now % 3) / 1.2
            shine.Offset = Vector2.new(ph <= 1 and (-1 + 2 * ph) or 1, 0)
        end)
        TweenService:Create(rootScale, TweenInfo.new(0.85, Enum.EasingStyle.Back), { Scale = 1 }):Play()
        TweenService:Create(root, TweenInfo.new(0.8, Enum.EasingStyle.Quint), { Rotation = 0 }):Play()
        TweenService:Create(group, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
        if shadow then TweenService:Create(shadow, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { ImageTransparency = 0.3 }):Play() end

        self.gui, self.blur, self.root, self.rootScale, self.group, self.shadow = gui, blur, root, rootScale, group, shadow
        self.status, self.pctLabel, self.fill, self.logBox = status, pctLabel, fill, logBox
        self.TweenService = TweenService
        self.esc, self.hex = esc, hex
        return self
    end

    local function addLine(self, msg, level)
        self.order = self.order + 1
        local line = make("TextLabel", { LayoutOrder = self.order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 13),
            AutomaticSize = Enum.AutomaticSize.Y, RichText = true, Font = Enum.Font.Code, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true, TextColor3 = LEVEL_COLOR[level] or PAL.sub, TextTransparency = 1, ZIndex = 7,
            Text = string.format('<font color="%s">%5.2fs</font>  %s', hex(PAL.sub), os.clock() - self.t0, esc(msg)) }, self.logBox)
        self.TweenService:Create(line, TweenInfo.new(0.25, Enum.EasingStyle.Sine), { TextTransparency = 0 }):Play()
        task.defer(function() self.logBox.CanvasPosition = Vector2.new(0, 1e6) end)
    end

    function Loader:Progress(pct)
        if not pct or self.closing then return end
        pct = math.clamp(pct, 0, 100)
        if pct < self.pct then return end
        self.pct = pct
        self.TweenService:Create(self.fill, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Size = UDim2.fromScale(pct / 100, 1) }):Play()
        self.pctLabel.Text = math.floor(pct + 0.5) .. "%"
    end

    function Loader:Status(text)
        if not self.closing then self.status.Text = tostring(text) end
    end

    -- One log line. It appears after the previous line's hold time has passed
    -- (this yields, so call it from a thread, e.g. your loader script).
    function Loader:Log(msg, level, pct, hold)
        if self.closing then return end
        msg = tostring(msg)
        local now = os.clock()
        local slot = math.max(now, self.nextSlot)
        self.nextSlot = slot + (hold or self.hold)
        if slot > now then task.wait(slot - now) end
        if self.closing then return end
        addLine(self, msg, level or "info")
        if hold == nil or hold >= 0.2 then self:Status(msg) end   -- quick lines (assets) don't touch the status text
        self:Progress(pct)
    end

    -- steps = { { "text", function() ... end, holdSeconds }, ... }
    -- Progress is spread from `fromPct` to `toPct`. A step that errors stops the run and fails the loader.
    function Loader:Run(steps, fromPct, toPct)
        fromPct, toPct = fromPct or 0, toPct or 100
        for i, s in ipairs(steps) do
            self:Log(s[1], "info", fromPct + (toPct - fromPct) * (i - 1) / #steps, s[3])
            if s[2] then
                local ok, res = pcall(s[2], self)
                if not ok then self:Fail(s[1] .. ": " .. tostring(res)); return false end
                if type(res) == "string" then self:Log(res, "ok", nil, 0.15) end
            end
        end
        self:Progress(toPct)
        return true
    end

    function Loader:Destroy()
        self.closing = true
        if ENV.EXORA_ACTIVE_LOADER == self then ENV.EXORA_ACTIVE_LOADER = nil end
        pcall(function() self.conn:Disconnect() end)
        pcall(function() self.blur:Destroy() end)
        pcall(function() self.gui:Destroy() end)
    end

    local function closeAnim(self)
        if self.closing then return end
        self.closing = true
        local T, e = self.TweenService, Enum.EasingDirection.In
        T:Create(self.rootScale, TweenInfo.new(0.38, Enum.EasingStyle.Quint, e), { Scale = 0.82 }):Play()
        T:Create(self.root, TweenInfo.new(0.38, Enum.EasingStyle.Quint, e), { Rotation = 4 }):Play()
        T:Create(self.group, TweenInfo.new(0.38, Enum.EasingStyle.Sine), { GroupTransparency = 1 }):Play()
        if self.shadow then T:Create(self.shadow, TweenInfo.new(0.38, Enum.EasingStyle.Sine), { ImageTransparency = 1 }):Play() end
        T:Create(self.blur, TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = 0 }):Play()
        task.wait(0.45)
        self:Destroy()
    end

    -- Waits until `minTime` has passed, prints "Loaded in ...", closes the window. Safe to call twice.
    function Loader:Finish()
        if self.finished or self.closing then return end
        self.finished = true
        local rem = self.minTime - (os.clock() - self.t0)
        if rem > 0 then task.wait(rem) end
        if self.closing then return end
        addLine(self, string.format("Loaded in %.2fs", os.clock() - self.t0), "ok")
        self:Progress(100)
        self.status.Text = "Loaded"
        self.pctLabel.TextColor3 = PAL.ok
        task.wait(0.8)
        closeAnim(self)
    end

    function Loader:Fail(msg)
        if self.closing then return end
        self.finished = true
        addLine(self, tostring(msg), "err")
        self.status.Text = "Load failed"
        self.status.TextColor3 = PAL.err
        self.fill.BackgroundColor3 = PAL.err
        task.delay(9, function() if not self.closing then closeAnim(self) end end)
    end
end

return Loader
