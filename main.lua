local ENV = (getgenv and getgenv()) or _G
local OFFICIAL = "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"
local BASE = ENV.EXORA_BASE or OFFICIAL

--==============================================================================
-- EXORA UI library. It is only the interface (loader window, menu, theme, config profiles, overlay kit) and knows nothing
-- about any game: a game script (games/<name>.lua, started by loader.lua) describes the menu and brings the game logic.
--
--   local EXORA = loadstring(game:HttpGet(".../main.lua"))()
--
--   -- loader window
--   local L = EXORA.Loader.new({ title = "exora", minTime = 4.4, hold = 0.4 })
--   L:Log("text" [, "info"|"ok"|"warn"|"err" [, percent [, holdSeconds]]])        -- one log line
--   L:Run({ { "Step text", function() ... end, holdSeconds }, ... })              -- steps with text + time
--   L:Progress(percent)  L:Status(text)  L:Fail(reason)  L:Finish()  L:Destroy()
--
--   -- row constructors for the pages (also exported: COLN, COLORS, hexOf, colorFrom, ACT_MODES, ACT_DESC, TOG_DESC)
--   EXORA.T(label, default [, cb])                         toggle
--   EXORA.S(label, default, min, max [, suffix [, cb]])    slider
--   EXORA.D(label, default, options [, cb])                dropdown (options = EXORA.COLN gives a colour picker)
--   EXORA.K(label, default [, cb])                         key bind
--   EXORA.KM(label, default, modeKey, modes, defaultMode, descriptions)   key bind with a behaviour (Hold / Toggle / Always)
--   EXORA.B(label, buttonText, fn)                         button
--
--   -- build the menu (loader optional)
--   EXORA.Start(L, {
--       id       = "name",              -- the game's short name
--       pages    = { { name = "Combat", id = "Home", icon = "gamepad", tabs = { { name = "Tab", id = "OldTab", left = { rows }, right = { rows } } } } },
--                                         -- a row is saved under "<page id>/<tab id>/<label>" (id defaults to the name); a row may carry its own
--                                         -- `key`, so it can sit in any tab (or the page / tab can be renamed) and keep what the user saved
--                                         -- a page called "Settings" adds its tabs / rows to the built-in Settings page
--       simple   = { ["Row Label"] = "Plain words shown instead", ... },
--       defaults = { ["Some/Value"] = "", ... },            -- values that must exist before the saved config is loaded
--       status   = { saved = key, friends = key, teams = key },   -- Values keys behind EXORA.STATUS (per-player friendly / neutral / enemy)
--       deps     = function(h) end,     -- h = { on, isnt, all, any, tabOf, dep, PAGES, Values }: rows shown only while a master is on
--       features = function(ctx) end,   -- the game logic; ctx = the menu's internals (Values, theme, widgets, getters)
--   })
--
--   After Start: getgenv().EXORA = { Values, Get, OnChanged, Toggle, IsVisible, Win, SetTheme, SetScale, Save, Config, STATUS, Unload }
--   and getgenv().EXORA_OV = the overlay kit (toasts, movable glass windows).
--==============================================================================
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
        fromPct, toPct = fromPct or 0, toPct or 30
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

--==============================================================================
-- Shared helpers: colour presets and the row constructors the game script builds its pages with
--==============================================================================
-- colour presets for the Visuals / Lighting dropdowns (the menu has no colour picker)
local COLORS = {
    White = Color3.fromRGB(255, 255, 255), Gray = Color3.fromRGB(120, 120, 120), Black = Color3.fromRGB(10, 10, 10),
    Red = Color3.fromRGB(255, 70, 70), Orange = Color3.fromRGB(255, 150, 50), Yellow = Color3.fromRGB(255, 225, 80),
    Green = Color3.fromRGB(80, 230, 120), Cyan = Color3.fromRGB(80, 220, 255), Blue = Color3.fromRGB(80, 120, 255),
    Purple = Color3.fromRGB(176, 150, 255), Pink = Color3.fromRGB(255, 130, 200),
    Dark = Color3.fromRGB(30, 30, 30), Lavender = Color3.fromRGB(249, 217, 255), Lime = Color3.fromRGB(0, 255, 0),
    Sky = Color3.fromRGB(0, 155, 255), Ice = Color3.fromRGB(105, 205, 255),
}
local COLN = { "White", "Gray", "Black", "Dark", "Red", "Orange", "Yellow", "Green", "Lime", "Cyan", "Sky", "Ice", "Blue", "Purple", "Pink", "Lavender" }
local function hexOf(c) return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
-- a stored colour is "#RRGGBB" (from the picker) or an old preset name ("Cyan"); anything else falls back
local colorFrom
do
    local memo = {}   -- parsed hex colours (this runs for every ESP element every frame)
    colorFrom = function(val, fb)
        if typeof(val) == "Color3" then return val end
        if type(val) == "string" then
            local m = memo[val]
            if m then return m end
            if #val == 7 and val:sub(1, 1) == "#" then
                local ok, c = pcall(Color3.fromHex, val)
                if ok and c then memo[val] = c; return c end
            end
            if COLORS[val] then return COLORS[val] end
        end
        return fb or Color3.new(1, 1, 1)
    end
end

local function T(l, d, cb) return { t = "toggle", l = l, d = d and true or false, cb = cb } end
local function S(l, d, mn, mx, sfx, cb) return { t = "slider", l = l, d = d, min = mn, max = mx, sfx = sfx or "", cb = cb } end
local function D(l, d, o, cb)
    if o == COLN then return { t = "color", l = l, d = hexOf(colorFrom(d)), cb = cb } end   -- colour rows get the picker
    return { t = "drop", l = l, d = d, o = o, cb = cb }
end
local function K(l, d, cb) return { t = "key", l = l, d = d, cb = cb } end
local function B(l, txt, fn) return { t = "button", l = l, txt = txt, fn = fn } end
-- a key bind with a behaviour: right-click its key button to pick how the key acts (stored next to it as `mkey`)
local function KM(l, d, mkey, opts, def, desc) return { t = "key", l = l, d = d, mode = { key = mkey, o = opts, def = def, desc = desc } } end
local ACT_MODES = { "Hold", "Toggle", "Always" }
local ACT_DESC = { Hold = "active while the key is held", Toggle = "press to switch on / off", Always = "always on, no key needed" }
local TOG_DESC = { Toggle = "press to switch on / off", Hold = "active while the key is held", Always = "always on, no key needed" }

--==============================================================================
-- Menu. EXORA.Start(loader?, def) builds it; with a loader it logs into it and opens the menu when the loader closes.
-- `def` is what the game script supplies (see the header).
--==============================================================================
local function Start(loader, def)
def = def or {}   -- what the game script supplies: id, pages, simple, defaults, deps, features (see the header)
local function LOG(msg, level, pct, hold)
    if loader then pcall(loader.Log, loader, msg, level, pct, hold) end
end

if ENV.EXORA_UNLOAD then pcall(ENV.EXORA_UNLOAD) end

local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local RunService   = game:GetService("RunService")
local Lighting     = game:GetService("Lighting")
local HttpService  = game:GetService("HttpService")
local TextService  = game:GetService("TextService")
local CoreGui      = game:GetService("CoreGui")

local conns = {}
local function track(c) conns[#conns + 1] = c return c end

local ASSET_NAMES = { "logo", "gamepad", "crosshair", "scan", "radar", "rocket", "gear", "search",
    "moon", "sun", "chevron", "check", "grip", "resize", "grain", "sheen", "shadow", "glow", "close",
    "neondot", "exora", "cursor_ew" }

local A = {}

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function b64decode(data)
    local map = {}
    for i = 1, 64 do map[B64:sub(i, i)] = i - 1 end
    local out, buf, bits = {}, 0, 0
    for c in data:gmatch("[%w%+/]") do
        buf = buf * 64 + map[c]; bits = bits + 6
        if bits >= 8 then
            bits = bits - 8
            local div = 2 ^ bits
            out[#out + 1] = string.char(math.floor(buf / div) % 256)
            buf = buf % div
        end
    end
    return table.concat(out)
end

-- The workspace folder used to be called "NOVA": once, take over what is in it (cached assets, saved config, named profiles).
do
    local function copyDir(from, to)
        pcall(function() if not isfolder(to) then makefolder(to) end end)
        for _, f in ipairs(listfiles(from)) do
            local name = f:match("([^/\\]+)$")
            if isfolder(f) then copyDir(f, to .. "/" .. name)
            elseif not isfile(to .. "/" .. name) then writefile(to .. "/" .. name, readfile(f)) end
        end
    end
    pcall(function()
        if not (isfolder and listfiles and readfile and writefile and makefolder) then return end
        if not isfolder("NOVA") or (isfile("EXORA/.migrated")) then return end
        copyDir("NOVA", "EXORA")
        writefile("EXORA/.migrated", "1")
    end)
end

local function loadAssets()
    if not (writefile and getcustomasset and isfile and makefolder) then return end
    pcall(function() if not isfolder("EXORA") then makefolder("EXORA") end end)
    pcall(function() if not isfolder("EXORA/assets") then makefolder("EXORA/assets") end end)
    local total = #ASSET_NAMES
    local pending = total
    LOG("Loading assets (" .. total .. ")", "info", 30)
    for _, name in ipairs(ASSET_NAMES) do
        task.spawn(function()
            local path = "EXORA/assets/" .. name .. ".png"
            local how = "failed"
            local ok = pcall(function()

                local have = isfile(path) and readfile(path):sub(2, 4) == "PNG" and #readfile(path) > 60 and not ENV.EXORA_EMBED
                if have then how = "cached" end
                if not have then
                    local data
                    if ENV.EXORA_EMBED and ENV.EXORA_EMBED[name] then data = b64decode(ENV.EXORA_EMBED[name])
                    elseif ENV.EXORA_TOKEN then
                        local req = (syn and syn.request) or request or http_request
                        local res = req({ Url = BASE .. "assets/" .. name .. ".png", Method = "GET",
                            Headers = { Authorization = "token " .. ENV.EXORA_TOKEN } })
                        data = res and res.Body
                    else
                        -- from BASE (maybe a local test server); a file it does not have is taken from the official repo
                        local okd, d = pcall(game.HttpGet, game, BASE .. "assets/" .. name .. ".png")
                        if (not okd or type(d) ~= "string" or d:sub(2, 4) ~= "PNG") and BASE ~= OFFICIAL then
                            okd, d = pcall(game.HttpGet, game, OFFICIAL .. "assets/" .. name .. ".png")
                        end
                        data = okd and d or nil
                    end
                    if data and #data > 60 and data:sub(2, 4) == "PNG" then writefile(path, data); how = "downloaded" end
                end
                if isfile(path) then A[name] = getcustomasset(path) end
            end)
            pending = pending - 1
            LOG(name .. ".png " .. how, how == "failed" and "warn" or "info", 30 + 60 * (total - pending) / total, 0.09)
        end)
    end
    local t0 = os.clock()
    while pending > 0 and os.clock() - t0 < 20 do task.wait(0.05) end
    if pending > 0 then LOG("Asset loading timed out (" .. pending .. " left)", "warn", 90) end
end
loadAssets()
LOG("Building interface", "info", 92)

local function new(class, props, parent)
    local o = Instance.new(class)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    if o:IsA("GuiButton") then o.AutoButtonColor = false end
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
        o.Text = ""
        o.RichText = false
    end
    for k, v in pairs(props or {}) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local EASE = Enum.EasingStyle.Quint
local AnimOn, AnimMul = true, 1
local task = setmetatable({
    delay = function(t, f, ...)
        t = AnimOn and (t or 0) * AnimMul or 0
        return task.delay(t, f, ...)
    end,
}, { __index = task })
local function tw(o, props, t, style, dir)
    if t and t > 0 then t = AnimOn and t * AnimMul or 0 end
    if not t or t <= 0 then
        for k, v in pairs(props) do pcall(function() o[k] = v end) end
        return
    end
    local tween = TweenService:Create(o, TweenInfo.new(t, style or EASE, dir or Enum.EasingDirection.Out), props)
    tween:Play()
    return tween
end

local function popFx(btn, hover)
    hover = hover or 1.06
    local s = btn:FindFirstChild("PopScale") or Instance.new("UIScale")
    s.Name = "PopScale"; s.Parent = btn
    local over = false
    btn.MouseEnter:Connect(function() over = true; if AnimOn then tw(s, { Scale = hover }, 0.18, Enum.EasingStyle.Back) end end)
    btn.MouseLeave:Connect(function() over = false; s.Scale = 1 end)
    btn.MouseButton1Down:Connect(function() if AnimOn then tw(s, { Scale = 0.92 }, 0.08, Enum.EasingStyle.Quad) end end)
    btn.MouseButton1Up:Connect(function() if AnimOn then tw(s, { Scale = over and hover or 1 }, 0.3, Enum.EasingStyle.Back) else s.Scale = 1 end end)
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function round(v) return math.floor(v + 0.5) end

local function setFont(o, weight)
    local ok = pcall(function()
        o.FontFace = Font.new("rbxasset://fonts/families/Roboto.json", weight or Enum.FontWeight.Medium)
    end)
    if not ok then
        o.Font = (weight == Enum.FontWeight.Bold or weight == Enum.FontWeight.SemiBold) and Enum.Font.GothamBold or Enum.Font.GothamMedium
    end
end

local function textW(text, size)
    local ok, r = pcall(function()
        return TextService:GetTextSize(text, size, Enum.Font.GothamMedium, Vector2.new(9999, 9999)).X
    end)
    return ok and r or (#text * size * 0.55)
end

local function corner(o, r)
    return new("UICorner", { CornerRadius = r and UDim.new(0, r) or UDim.new(1, 0) }, o)
end

local function pointIn(o, m)
    local p, s = o.AbsolutePosition, o.AbsoluteSize
    return m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
end

local C = Color3.fromRGB
local THEMES = {
    dark = {

        tint = C(7, 7, 8),       tintT = 0.26,
        panelStroke = C(200, 175, 255), panelStrokeT = 0,
        pill = C(12, 12, 13),    pillT = 0.06,
        pillStroke = C(190, 170, 255), pillStrokeT = 0.84,
        row = C(11, 12, 13),     rowT = 0.1,
        rowStroke = C(190, 170, 255), rowStrokeT = 0.88,
        onStrokeT = 0.62,
        ctrl = C(22, 20, 31),    ctrlT = 0.05,
        ctrlStroke = C(200, 175, 255), ctrlStrokeT = 0.78,
        text = C(226, 225, 232), sub = C(130, 128, 140),
        accent = C(245, 245, 250), accentInk = C(14, 14, 18),

        purple = C(166, 118, 255), knobOn = C(166, 118, 255),
        trackOff = C(12, 12, 16), trackOffT = 0.35, trackOn = C(16, 14, 24), trackOnT = 0.35,
        knob = C(128, 127, 136),
        sliderTrack = C(52, 51, 60), sliderFill = C(166, 118, 255),
        grainT = 0.94, glowT = 0.93, sheenT = 0.55, shadowT = 0.3,
        popup = C(16, 15, 22),   popupT = 0.03,
        tabOn = C(255, 255, 255), tabOnT = 0.88,

        tabFill = C(21, 21, 23), tabFillT = 0, tabFillEnd = C(133, 158, 144),
        tabRim = C(170, 150, 255), tabRimT = 0.72, tabRimT2 = 0.84,
        tabText = C(196, 197, 199), tabTextOn = C(236, 236, 240),
        zone = C(170, 120, 255),
        divider = C(255, 255, 255), dividerT = 0.88,
    },
    light = {
        tint = C(214, 217, 213), tintT = 0.38,
        panelStroke = C(255, 255, 255), panelStrokeT = 0.15,
        pill = C(240, 241, 239), pillT = 0.3,
        pillStroke = C(255, 255, 255), pillStrokeT = 0.2,
        row = C(232, 234, 231),  rowT = 0.4,
        rowStroke = C(255, 255, 255), rowStrokeT = 0.3,
        onStrokeT = 0.3,
        ctrl = C(246, 246, 244), ctrlT = 0.15,
        ctrlStroke = C(255, 255, 255), ctrlStrokeT = 0.2,
        text = C(36, 38, 40),    sub = C(112, 114, 118),
        accent = C(50, 52, 56),  accentInk = C(246, 246, 246),
        purple = C(160, 110, 250), knobOn = C(160, 110, 250),
        trackOff = C(222, 224, 221), trackOffT = 0.05, trackOn = C(218, 212, 238), trackOnT = 0,
        knob = C(56, 56, 62),
        sliderTrack = C(176, 178, 176), sliderFill = C(160, 110, 250),
        grainT = 0.9, glowT = 0.5, sheenT = 0.45, shadowT = 0.68,
        popup = C(246, 247, 245), popupT = 0.03,
        tabOn = C(255, 255, 255), tabOnT = 0.1,
        tabFill = C(246, 246, 244), tabFillT = 0.25, tabFillEnd = C(232, 232, 236),
        tabRim = C(190, 160, 255), tabRimT = 0.45, tabRimT2 = 0.65,
        tabText = C(92, 94, 98), tabTextOn = C(36, 38, 40),
        zone = C(120, 80, 220),
        divider = C(80, 80, 90), dividerT = 0.86,
    },
}
local mode = "dark"
local themed, hooks = {}, {}

-- token = a THEMES key, or a function returning the colour / transparency for the current theme AND state (it is called
-- when the theme wave reaches the element, so state-dependent looks survive a theme change)
local function reg(o, prop, token)
    themed[#themed + 1] = { o, prop, token }
    if type(token) ~= "function" then o[prop] = THEMES[mode][token] end
    return o
end

-- host (optional) = the GuiObject the hook repaints; it tells the theme wave when to run it
local function hook(fn, host) hooks[#hooks + 1] = { fn, host } end

local NEON = C(200, 175, 255)
local irid = {}
local function seqFor(strength)
    local l, l2, mid, r2, r = 0.70, 0.85, 0.96, 0.92, 0.88
    if mode == "light" then l, l2, mid, r2, r = 0.35, 0.55, 0.78, 0.68, 0.62 end
    local k = (strength or 0) * 0.12
    return NumberSequence.new({
        NumberSequenceKeypoint.new(0, clamp(l - k, 0, 1)), NumberSequenceKeypoint.new(0.15, clamp(l2 - k, 0, 1)),
        NumberSequenceKeypoint.new(0.5, clamp(mid - k, 0, 1)), NumberSequenceKeypoint.new(0.85, clamp(r2 - k, 0, 1)),
        NumberSequenceKeypoint.new(1, clamp(r - k, 0, 1)),
    })
end
local function iridescent(stroke, phase, strength)
    stroke.Color = NEON
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(Color3.new(1, 1, 1))
    g.Transparency = seqFor(strength)
    g.Rotation = 0
    g.Parent = stroke
    local rec = { g = g, phase = phase or 35, strength = strength or 0, stroke = stroke }
    irid[#irid + 1] = rec
    return rec
end
local function refreshIrid()
    local keep = {}
    for _, r in ipairs(irid) do
        if r.stroke.Parent then
            keep[#keep + 1] = r
            if not r.fixed then r.g.Transparency = seqFor(r.strength) end
        end
    end
    irid = keep
end

local function applyTheme(t)
    -- ENV.EXORA_WAVE is set by the theme switch (see themeWipe): { delay = function(guiObject) -> seconds until the wave edge reaches it, D = duration }
    local wave = ENV.EXORA_WAVE
    ENV.EXORA_WAVE = nil
    local function value(e) local tok = e[3]; if type(tok) == "function" then return tok() end return THEMES[mode][tok] end
    local keep = {}
    for _, e in ipairs(themed) do
        local o = e[1]
        if o.Parent then
            keep[#keep + 1] = e
            local d = wave and wave.delay(o) or 0
            if d > 0.02 then
                task.delay(d, function() if o.Parent then tw(o, { [e[2]] = value(e) }, t) end end)   -- the wave edge has just touched it
            else
                tw(o, { [e[2]] = value(e) }, t)
            end
        end
    end
    themed = keep
    local kh = {}
    for _, h in ipairs(hooks) do
        local fn, host = h[1], h[2]
        if wave and host then
            if host.Parent then
                kh[#kh + 1] = h
                local d = wave.delay(host)
                if d > 0.02 then task.delay(d, function() pcall(fn, t) end) else pcall(fn, t) end
            end
        else
            local ok, alive = pcall(fn, t)
            if ok and alive ~= false then kh[#kh + 1] = h end
        end
    end
    hooks = kh
    if wave then task.delay(wave.D * 0.45, refreshIrid) else refreshIrid() end
end

local Values, Listeners = {}, {}

-- ===== player status: friendly / neutral / enemy =====
-- One status per player, for whatever the game script does with it (colours, target filters, "Show ..." toggles).
-- Your own choice wins and is saved by user name; without one: Roblox friends are friendly (if on), then teams, else neutral.
-- The Values keys come from the game script: def.status = { saved = "<key of a text value>", friends = "<key of a toggle>", teams = "<key of a toggle>" }
-- (kept in ONE table: a Lua chunk may only have 200 top-level locals)
local STATUS = {}
do
    local saved, raw, friend = {}, nil, {}
    local SK = def.status or {}
    local KEY = SK.saved or "Status/Saved Statuses"
    local function parse()
        local r = Values[KEY] or ""
        if r == raw then return end
        raw, saved = r, {}
        for name, st in r:gmatch("([^=;]+)=(%a+)") do
            if st == "friendly" or st == "enemy" or st == "neutral" then saved[name] = st end
        end
    end
    local function save()
        local parts = {}
        for name, st in pairs(saved) do parts[#parts + 1] = name .. "=" .. st end
        table.sort(parts)
        Values[KEY] = table.concat(parts, ";"); raw = Values[KEY]
        if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
    end
    function STATUS.get(p)   -- status, decided-by-you
        parse()
        local s = saved[p.Name]
        if s then return s, true end
        local me = game:GetService("Players").LocalPlayer
        if SK.friends and Values[SK.friends] then
            local f = friend[p.UserId]
            if f == nil then   -- IsFriendsWith asks the web: look it up once, in the background
                friend[p.UserId] = false
                task.spawn(function() local ok, r = pcall(me.IsFriendsWith, me, p.UserId); friend[p.UserId] = ok and r and true or false end)
            elseif f then return "friendly", false end
        end
        if SK.teams and Values[SK.teams] and me.Team ~= nil and p.Team ~= nil then
            return (p.Team == me.Team) and "friendly" or "enemy", false
        end
        return "neutral", false
    end
    function STATUS.set(p, st) saved[p.Name] = st; save() end
    function STATUS.reset() saved = {}; save() end
end

local unloadFn, resetLayoutFn, setBlurFn
-- named config profiles (Settings > Profiles): filled in after the menu core exists
local CFG = { list = function() return { "None" } end }
CFG.saved = D("Saved Configs", "None", { "None" })
CFG.saved.refresh = function() CFG.saved.o = CFG.list() end   -- the list is re-read from disk every time it is opened
-- ===== menu content comes from the game script (def.pages); the built-in Settings page is added here =====
local PAGES = {}
do
    -- A game page named "Settings" does not replace the built-in one: its tabs come after these, and the rows of a tab with the
    -- same name are appended to that tab (e.g. a game adds its own overlay switches to Config).
    local settings = { name = "Settings", icon = "gear", tabs = {
        { name = "Interface", left = {
            T("Remember Last Page", true),
            T("Animate Transitions", true, function(v) AnimOn = v and true or false end),
            T("Show Descriptions", true),
            T("Show Tooltips", true),
            S("Animation Speed", 60, 10, 100, "%", function(v) AnimMul = 60 / clamp(v, 10, 100) end),
            T("Limit Idle Updates", true),
            T("Pause When Hidden", true), T("Reduce Background Work", false), T("Use Adaptive Refresh", true), S("Refresh Limit", 60, 30, 240, " hz"),
        }, right = {
            T("Background Blur", true, function(v) if setBlurFn then setBlurFn() end end),
            S("Blur Strength", 10, 0, 40, "", function() if setBlurFn then setBlurFn() end end),
            KM("Menu Key", "RightShift", "Menu Key Mode", { "Toggle", "Hold" }, "Toggle", { Toggle = "press to open / close", Hold = "open only while held" }),
            S("UI Scale", 130, 80, 200, "%", function(v) if ENV.EXORA then ENV.EXORA.SetScale(v) end end),
            T("Screen Pals", false, function(v) if ENV.EXORA_PALS then ENV.EXORA_PALS(v and true or false) end end),
            S("Pal Size", 100, 60, 160, "%"),
            T("Pals Follow Mouse", false),
            T("Pal Chat", true),
            T("Pal Emotes", true),   -- dances, laughs, ... (Roblox emotes + the ones the account owns)
            T("Pal Styles", true),   -- they swap walking styles: ninja, zombie, robot, ...
            T("Pal Fights", true),   -- when they meet they sometimes have a fight (punches and kicks)
            D("Theme", "Dark", { "Dark", "Light" }, function(v) if ENV.EXORA then ENV.EXORA.SetTheme(v:lower()) end end),
            B("Reset Layout", "Reset", function() if resetLayoutFn then resetLayoutFn() end end),
            B("Unload Exora", "Unload", function() if unloadFn then unloadFn() end end),
        } },
        { name = "Config", left = {
            T("Auto Save", true), T("Save Layout", true), T("Save Window Position", true),
            B("Save Now", "Save", function() if ENV.EXORA then ENV.EXORA.Save() end end),
        }, right = {
            D("Language", "English", { "English", "Русский", "Deutsch", "Español" }),
            T("Streamer Mode", false),
        } },
        { name = "Profiles", left = {
            { t = "input", l = "Config Name", d = "", ph = "e.g. legit, rage" },
            CFG.saved,
            B("Save Config", "Save", function() CFG.save() end),
            B("Load Config", "Load", function() CFG.load() end),
            B("Delete Config", "Delete", function() CFG.delete() end),
        }, right = {
            T("Load Layout With Config", true),
            B("Copy To Clipboard", "Copy", function() CFG.copy() end),
            { t = "input", l = "Import Config", d = "", ph = "paste config text, Enter", raw = true, onText = function(s) CFG.import(s) end },
            B("Reset All Settings", "Reset", function() CFG.reset() end),
        } },
        -- the overlay windows every game gets (code: overlays.lua). The watermark rows keep their old saved keys ("Settings/Config/...")
        { name = "Overlay", left = (function()
            local rows = {
                T("Show Watermark", true),
                T("Watermark Player", true), { t = "input", l = "Watermark Text", d = "", ph = "your own text" },
                T("Watermark FPS", true), T("Watermark Ping", true), T("Watermark Time", true), T("Watermark Graph", true),
                D("Watermark Dock", "Free", { "Free", "Top left", "Top", "Top right", "Bottom left", "Bottom", "Bottom right" }),
            }
            for _, r in ipairs(rows) do r.key = "Settings/Config/" .. r.l end
            return rows
        end)(), right = {
            T("Show Keybinds", true), D("Keybinds Style", "Minimal", { "Minimal", "Detailed" }), T("Keybind Hints", true),
            B("Reset Overlay Positions", "Reset", function() if ENV.EXORA_OV then ENV.EXORA_OV.resetWins() end end),
        } },
    } }
    -- Contributes: plain text rows (t = "label": no value, no control), list split over the two columns
    do
        local names = {
            "Perplexity Enterprise Pro", "Mistral (Le Chat) Enterprise", "Qwen (Alibaba Cloud) Enterprise", "GigaChat (Сбер) Бизнес / Pro",
            "Cursor Ultra / Enterprise", "GitHub Copilot Enterprise", "Midjourney Mega", "Flux Pro / Enterprise (BFL)", "Ideogram Pro",
            "Leonardo AI Maestro Unlimited", "Krea AI Max / Enterprise", "Magnific AI Enterprise", "Sora (ChatGPT Pro)",
            "Runway Unlimited / Enterprise", "Kling AI Premier", "Luma Dream Machine Unlimited", "HeyGen Enterprise", "Suno Premier",
            "Udio Pro", "ElevenLabs Enterprise / Business", "ChatGPT Pro", "Gemini Carbon / AI Ultra", "DeepSeek API / Enterprise",
            "Claude Ultra / Max", "Алиса Про (Яндекс Плюс с Алисой Про)", "Siri (Apple Intelligence)", "Alexa Plus",
            "Шедеврум (Яндекс Плюс)", "Google AI Ultra", "Character.AI+ (c.ai+)", "Grok SuperGrok / X Premium+", "Lemonade.gg Pro / Studio",
            "Балтика", "АвтоВАЗ", "Сбербанк", "Красное & Белое", "Почта России", "Газпром", "Яндекс", "ВкусВилл", "Додо Пицца", "Роскосмос",
            "DNS", "Ozon", "Wildberries", "РЖД", "Аэрофлот", "Т-Банк (Тинькофф)", "Магнит", "Пятёрочка", "МТС", "Билайн", "МегаФон",
            "ВКонтакте", "Ростелеком", "СДЭК", "Авито", "2ГИС", "КАМАЗ", "Лента", "Фикс Прайс", "Лукойл", "Мосфильм", "Союзмультфильм",
        }
        -- file names of the pictures (assets/contrib/<slug>.png in the assets repo), same order as `names`
        local slugs = {
            "perplexity", "mistral", "qwen", "gigachat", "cursor", "copilot", "midjourney", "flux", "ideogram", "leonardo", "krea", "magnific",
            "sora", "runway", "kling", "luma", "heygen", "suno", "udio", "elevenlabs", "chatgpt", "gemini", "deepseek", "claude", "alisa", "siri",
            "alexa", "shedevrum", "googleai", "characterai", "grok", "lemonade", "baltika", "avtovaz", "sber", "kb", "pochta", "gazprom", "yandex",
            "vkusvill", "dodo", "roscosmos", "dns", "ozon", "wb", "rzd", "aeroflot", "tbank", "magnit", "pyaterochka", "mts", "beeline", "megafon",
            "vk", "rostelecom", "cdek", "avito", "dgis", "kamaz", "lenta", "fixprice", "lukoil", "mosfilm", "souzmult",
        }
        -- top block: the main contributors (one card per column), then a divider, then everyone else
        -- A header's line is drawn by the LEFT header only (span) and reaches across both columns; the right one is an empty spacer.
        -- ======= DESCRIPTIONS: write your own text between the quotes (shown under the nickname, up to ~3 lines). "" = no description. =======
        local DESC = {
            m4kerscript = "",
            neverioser  = "",
        }
        -- SIT: 3D avatars sitting on the owner cards and playing animations (set false to turn them off).
        local SIT = true    -- 3D avatars sitting on the cards and animated (built and driven by hand)
        local BODY = false   -- alternative: a flat full-body avatar picture from Roblox instead
        local mh =(DESC.m4kerscript ~= "" or DESC.neverioser ~= "") and 92 or 64   -- both cards share one height (the columns stay level)
        local left = {
            -- the tall header leaves room above each owner card for the avatar that sits on it
            { t = "label", header = true, span = true, capTop = SIT or BODY, featured = true, h = (SIT or BODY) and 84 or 24, l = "OWNERS" },
            -- roblox: account name, picture + names come live. sit: the character sits on the card's top edge; sitAnim: animation id to loop
            -- (without one the character gets a built-in sitting pose with swinging legs)
            { t = "label", featured = true, h = mh, l = "m4kerscript", roblox = "m4kerscript", desc = DESC.m4kerscript, sit = SIT, body = BODY, drop = 11, yaw = 8, sitAnim = 82658426526777 },   -- m4kerscript: his own animation
        }
        local right = {
            { t = "label", spacer = true, h = (SIT or BODY) and 84 or 24, l = "" },
            { t = "label", featured = true, h = mh, l = "neverioser", roblox = "neverioser", desc = DESC.neverioser, sit = SIT, body = BODY, drop = 10, yaw = 8, sitAnim = 2506281703, sitOver = 10714359093 },   -- neverioser: sitting (Roblox sit) + the arms of the "Hello" emote (waving); sitOver = "legs" = built-in swinging legs instead
        }

        local function pair(l, r) left[#left + 1] = l; right[#right + 1] = r end
        pair({ t = "label", header = true, span = true, h = 34, l = "CONTRIBUTORS" }, { t = "label", spacer = true, h = 34, l = "" })
        local half = math.ceil(#names / 2)
        for i, n in ipairs(names) do
            -- h: card height; slug: picture from assets/contrib (img = "rbxassetid://..." would take an uploaded one instead)
            local row = { t = "label", l = n, h = 48, slug = slugs[i] }
            if i <= half then left[#left + 1] = row else right[#right + 1] = row end
        end
        settings.tabs[#settings.tabs + 1] = { name = "Contributes", left = left, right = right }
    end
    for _, pg in ipairs(def.pages or {}) do
        if pg.name == "Settings" then
            for _, tb in ipairs(pg.tabs or {}) do
                local mine
                for _, t in ipairs(settings.tabs) do if t.name == tb.name then mine = t break end end
                if mine then
                    for _, side in ipairs({ "left", "right" }) do
                        for _, r in ipairs(tb[side] or {}) do mine[side][#mine[side] + 1] = r end
                    end
                else
                    table.insert(settings.tabs, #settings.tabs, tb)   -- before Contributes: the credits stay the last tab
                end
            end
        else
            PAGES[#PAGES + 1] = pg
        end
    end
    PAGES[#PAGES + 1] = settings
    for _, pg in ipairs(PAGES) do for _, tb in ipairs(pg.tabs) do tb.left, tb.right = tb.left or {}, tb.right or {} end end
end

-- what the menu SHOWS for a row (plain words). Only the text on screen changes: the real name (spec.l / spec.key) stays the same,
-- so saved configs and the code keep working. A full "Page/Tab/Name" key wins over the plain name. The game adds its own (def.simple).
local SIMPLE = {
    -- Settings
    ["Animate Transitions"] = "Animations", ["Limit Idle Updates"] = "Save Power When Idle", ["Pause When Hidden"] = "Pause When Menu Hidden",
    ["Reduce Background Work"] = "Lower CPU Use", ["Use Adaptive Refresh"] = "Auto Refresh Rate", ["Refresh Limit"] = "Max Refresh Rate",
    ["Background Blur"] = "Blur",
    ["Keybinds Style"] = "Keybind List Style", ["Watermark Dock"] = "Watermark Position",
}
for k, v in pairs(def.simple or {}) do SIMPLE[k] = v end

local FLAT = {}
for pi, pg in ipairs(PAGES) do
    for ti, tb in ipairs(pg.tabs) do
        for _, side in ipairs({ "left", "right" }) do
            for _, spec in ipairs(tb[side]) do
                -- the saved key of a row: "<page id>/<tab id>/<label>" (id defaults to the name), unless the row carries its own `key`,
                -- so a row can be moved to another tab, and a page / tab renamed, without losing what the user saved
                spec.key = spec.key or ((pg.id or pg.name) .. "/" .. (tb.id or tb.name) .. "/" .. spec.l)
                spec.page, spec.tab = pi, ti
                if spec.t ~= "button" and spec.t ~= "label" and Values[spec.key] == nil then Values[spec.key] = spec.d end
                FLAT[#FLAT + 1] = spec
            end
        end
    end
end

-- extra values the game needs to exist before the config is loaded (e.g. positions of its movable overlay windows)
for k, v in pairs(def.defaults or {}) do if Values[k] == nil then Values[k] = v end end
for _, k in ipairs({ "Keybinds", "Watermark" }) do if Values["Overlay/Pos/" .. k] == nil then Values["Overlay/Pos/" .. k] = "" end end   -- movable overlay windows: "x,y" or empty = default place

-- Settings that only make sense while their master toggle is on: `spec.dep` is a predicate, and a row whose predicate is
-- false is not shown (renderContent skips it, syncDeps adds / removes it live when the master changes).
do
    local function on(k) return function() return Values[k] and true or false end end
    local function isnt(k, v) return function() return Values[k] ~= v end end
    local function all(...) local f = { ... }; return function() for _, g in ipairs(f) do if not g() then return false end end return true end end
    local function any(...) local f = { ... }; return function() for _, g in ipairs(f) do if g() then return true end end return false end end
    -- a tab is found by its id (the name when it has none)
    local function tabOf(pgName, tbName)
        for _, pg in ipairs(PAGES) do
            if (pg.id or pg.name) == pgName then
                for _, tb in ipairs(pg.tabs) do if (tb.id or tb.name) == tbName then return tb end end
            end
        end
    end
    -- a row is found by its saved key ("<page id>/<tab id>/<label>"), wherever it is shown; `side` is kept only for old call sites
    local function dep(pgName, tbName, side, label, fn)
        local key = pgName .. "/" .. tbName .. "/" .. label
        for _, s in ipairs(FLAT) do
            if s.key == key then s.dep = s.dep and all(s.dep, fn) or fn end
        end
    end

    -- Settings
    dep("Settings", "Interface", "right", "Blur Strength", on("Settings/Interface/Background Blur"))
    dep("Settings", "Interface", "left", "Refresh Limit", on("Settings/Interface/Use Adaptive Refresh"))
    dep("Settings", "Interface", "left", "Animation Speed", on("Settings/Interface/Animate Transitions"))
    for _, l in ipairs({ "Watermark Player", "Watermark FPS", "Watermark Ping", "Watermark Time", "Watermark Graph", "Watermark Dock" }) do
        dep("Settings", "Config", "right", l, on("Settings/Config/Show Watermark"))
    end
    dep("Settings", "Config", "right", "Watermark Text", all(on("Settings/Config/Show Watermark"), on("Settings/Config/Watermark Player")))
    dep("Settings", "Overlay", "right", "Keybind Hints", all(on("Settings/Overlay/Show Keybinds"), function() return Values["Settings/Overlay/Keybinds Style"] ~= "Minimal" end))
    dep("Settings", "Overlay", "left", "Keybinds Style", on("Settings/Overlay/Show Keybinds"))

    -- the game's own rules: def.deps(h) with h = { on, isnt, all, any, tabOf, dep, PAGES, Values }
    if def.deps then
        local ok, e = pcall(def.deps, { on = on, isnt = isnt, all = all, any = any, tabOf = tabOf, dep = dep, PAGES = PAGES, Values = Values })
        if not ok then warn("EXORA deps: " .. tostring(e)) end
    end
end

local CFG_PATH = "EXORA/config.json"
local DEFAULT_ZONES = { tabs = "top", search = "top", theme = "top", rail = "in_left" }
local Z = { tabs = "top", search = "top", theme = "top", rail = "in_left" }
local W, H = 500, 320
local winTL = nil
local page, tab = 1, 1
local railOpen = false
local railEdgeHover = false
local query = ""
local visible = true

local function loadConfig()
    if not (isfile and readfile) then return end
    local ok, cfg = pcall(function()
        if isfile(CFG_PATH) then return HttpService:JSONDecode(readfile(CFG_PATH)) end
    end)
    if not ok or type(cfg) ~= "table" then return end
    if cfg.mode == "light" or cfg.mode == "dark" then mode = cfg.mode end
    if type(cfg.values) == "table" then
        for k, v in pairs(cfg.values) do if Values[k] ~= nil and type(v) == type(Values[k]) then Values[k] = v end end
    end
    -- Settings/Config toggles decide what is restored
    if Values["Settings/Config/Save Layout"] ~= false then
        if type(cfg.zones) == "table" then
            for k, v in pairs(cfg.zones) do if Z[k] ~= nil and type(v) == "string" then Z[k] = v end end
        end
        if type(cfg.w) == "number" and type(cfg.h) == "number" then W, H = clamp(cfg.w, 470, 1100), clamp(cfg.h, 280, 760) end
    end
    if Values["Settings/Config/Save Window Position"] ~= false and type(cfg.x) == "number" and type(cfg.y) == "number" then
        winTL = Vector2.new(cfg.x, cfg.y)
    end
    if Values["Settings/Interface/Remember Last Page"] ~= false and type(cfg.page) == "number" and PAGES[cfg.page] then page = cfg.page end
    if type(cfg.railOpen) == "boolean" then railOpen = cfg.railOpen end
end
loadConfig()
AnimOn = Values["Settings/Interface/Animate Transitions"] ~= false
AnimMul = 60 / clamp(Values["Settings/Interface/Animation Speed"] or 60, 10, 100)
local UI = clamp((Values["Settings/Interface/UI Scale"] or 130) / 100, 0.7, 2)
if Values["Settings/Interface/Theme"] then Values["Settings/Interface/Theme"] = (mode == "light") and "Light" or "Dark" end

local holders = { CoreGui }
pcall(function() if gethui then holders[#holders + 1] = gethui() end end)
pcall(function() holders[#holders + 1] = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") end)
for _, holder in ipairs(holders) do
    pcall(function()
        for _, c in ipairs(holder:GetChildren()) do
            if c:IsA("ScreenGui") and c.Name:sub(1, 6) == "EXORA_" then c:Destroy() end
        end
    end)
end

local gui = new("ScreenGui", {
    Name = "EXORA_" .. HttpService:GenerateGUID(false):sub(1, 6), ResetOnSpawn = false, IgnoreGuiInset = true,
    DisplayOrder = 9999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Enabled = not loader,   -- stays hidden while the loader window is up
})
do
    local ok = pcall(function()
        if syn and syn.protect_gui then syn.protect_gui(gui) end
        gui.Parent = (gethui and gethui()) or CoreGui
    end)
    if not ok or not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
end

-- ===== overlay kit: HUD / toasts / radar / ESP tags share the menu's glass look (theme-aware) =====
do
    local O = {}
    O.new, O.reg, O.tw, O.corner = new, reg, tw, corner
    O.gui = new("ScreenGui", {
        Name = "EXORA_ov_" .. HttpService:GenerateGUID(false):sub(1, 6), ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 9990, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, gui.Parent)
    function O.col(tok) return THEMES[mode][tok] end
    function O.textW(s, size) return textW(s, size) end
    -- glass panel: pill fill + soft lilac rim, exactly like the menu rows
    function O.glass(class, props, parent, radius)
        local f = new(class, props, parent)
        reg(f, "BackgroundColor3", "pill"); reg(f, "BackgroundTransparency", "pillT")
        corner(f, radius ~= true and (radius or 8) or nil)
        local st = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
        reg(st, "Color", "pillStroke"); reg(st, "Transparency", "pillStrokeT")
        return f, st
    end
    function O.lbl(parent, size, tok, weight, props)
        local t = new("TextLabel", { BackgroundTransparency = 1, TextSize = size, AutomaticSize = Enum.AutomaticSize.XY,
            TextXAlignment = Enum.TextXAlignment.Left }, parent)
        for k, v in pairs(props or {}) do t[k] = v end
        setFont(t, weight); reg(t, "TextColor3", tok)
        return t
    end
    O.iridescent = iridescent

    -- the only thing that drags a window: a small dotted grip (visible while the menu is open)
    function O.gripBtn(parent)
        local f = new("Frame", { Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, Visible = false, ZIndex = 20 }, parent)
        local ic, prop = O.icon(f, "grip", 14, "sub")
        ic.Position = UDim2.fromScale(0.5, 0.5); ic.ZIndex = 21
        f.MouseEnter:Connect(function() ic[prop] = O.col("purple") end)
        f.MouseLeave:Connect(function() ic[prop] = O.col("sub") end)
        return f
    end

    -- ----- movable, dockable windows ------------------------------------------------------------------------
    -- A window is dragged ONLY by its dotted grip. Where you drop it is where it stays (position saved in the config);
    -- drop it on one of the highlighted zones around the menu (like the menu's own rail) and it is docked there and
    -- follows the menu. All coordinates here are GUI space (the overlay ScreenGui sits 58px above the screen origin in
    -- CoreGui, so AbsolutePosition and Position are never mixed).
    O.wins = {}
    local function mouse() return UIS:GetMouseLocation() end   -- same space as Position
    function O.canDrag() return ENV.EXORA and ENV.EXORA.IsVisible and ENV.EXORA.IsVisible() or false end
    local ZONE_LABEL = { right = "Right", left = "Left", top = "Top", top_left = "Top left", top_right = "Top right",
        bottom = "Bottom", bottom_left = "Bottom left", bottom_right = "Bottom right" }
    local ZONE_ID = {}
    for id, l in pairs(ZONE_LABEL) do ZONE_ID[l] = id end
    local function zonePose(zone, sz)   -- top-left of a window of size `sz` docked at `zone` of the menu
        local mx, my, mw, mh, _, _, _, pl, pr, pt, pb = ENV.EXORA.Win()
        local gap = 10
        local ty, by = my - sz.Y - gap - (pt or 0), my + mh + gap + (pb or 0)   -- keep clear of the floating rail
        if zone == "right" then return Vector2.new(mx + mw + gap + (pr or 0), my)
        elseif zone == "left" then return Vector2.new(mx - sz.X - gap - (pl or 0), my)
        elseif zone == "top" then return Vector2.new(mx + mw / 2 - sz.X / 2, ty)
        elseif zone == "top_left" then return Vector2.new(mx, ty)
        elseif zone == "top_right" then return Vector2.new(mx + mw - sz.X, ty)
        elseif zone == "bottom" then return Vector2.new(mx + mw / 2 - sz.X / 2, by)
        elseif zone == "bottom_left" then return Vector2.new(mx, by)
        else return Vector2.new(mx + mw - sz.X, by) end   -- bottom_right
    end

    local ghosts = {}
    local function showGhosts(w)
        local sz = w.win.AbsoluteSize
        for _, z in ipairs(w.zones) do
            local p = zonePose(z, sz)
            local f = new("Frame", { Position = UDim2.fromOffset(p.X, p.Y), Size = UDim2.fromOffset(sz.X, sz.Y), BackgroundColor3 = O.col("zone"),
                BackgroundTransparency = 1, ZIndex = 40 }, O.gui)
            corner(f, 14)
            local s = new("UIStroke", { Thickness = 1.5, Color = O.col("zone"), Transparency = 1 }, f)
            local l = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = ZONE_LABEL[z], TextSize = 11,
                TextColor3 = O.col("zone"), TextTransparency = 1, ZIndex = 41 }, f)
            setFont(l, Enum.FontWeight.SemiBold)
            tw(f, { BackgroundTransparency = 0.92 }, 0.2); tw(s, { Transparency = 0.7 }, 0.2); tw(l, { TextTransparency = 0.4 }, 0.2)
            ghosts[z] = f
        end
    end
    local function hiliteGhost(name)
        for z, f in pairs(ghosts) do
            local on = z == name
            tw(f, { BackgroundTransparency = on and 0.78 or 0.92 }, 0.1)
            local s, l = f:FindFirstChildOfClass("UIStroke"), f:FindFirstChildOfClass("TextLabel")
            if s then tw(s, { Transparency = on and 0.15 or 0.7 }, 0.1) end
            if l then tw(l, { TextTransparency = on and 0 or 0.4 }, 0.1) end
        end
    end
    local function hideGhosts()
        for _, f in pairs(ghosts) do
            local fr = f
            tw(fr, { BackgroundTransparency = 1 }, 0.15)
            local s, l = fr:FindFirstChildOfClass("UIStroke"), fr:FindFirstChildOfClass("TextLabel")
            if s then tw(s, { Transparency = 1 }, 0.15) end
            if l then tw(l, { TextTransparency = 1 }, 0.15) end
            task.delay(0.2, function() fr:Destroy() end)
        end
        ghosts = {}
    end
    local function pickZone(w, pos)   -- the zone whose docked rectangle is closest to the dragged window (or nil = stay free)
        local sz = w.win.AbsoluteSize
        local c = pos + sz / 2
        local best, bd
        for _, z in ipairs(w.zones) do
            local d = (zonePose(z, sz) + sz / 2 - c).Magnitude
            if not bd or d < bd then best, bd = z, d end
        end
        if best and bd < math.max(sz.X, sz.Y) * 0.7 then return best end
    end

    -- opts: zones = { "right", ... } it may dock to; dockKey = Values key holding "Free" / zone label; defDock = the default
    function O.drag(win, handle, key, grip, opts)
        opts = opts or {}
        local w = { win = win, handle = handle, key = key, grip = grip, zones = opts.zones or {}, dockKey = opts.dockKey,
            defDock = opts.defDock or "Free", dragging = false }
        O.wins[#O.wins + 1] = w
        local s = Values["Overlay/Pos/" .. key]
        if type(s) == "string" then
            local x, y = s:match("^(-?%d+),(-?%d+)$")
            if x then w.saved = Vector2.new(tonumber(x), tonumber(y)) end
        end
        function w.guiPos() return win.AbsolutePosition - O.gui.AbsolutePosition end
        -- how a free position is stored: GUI-space pixels by default; the ESP preview stores it relative to the menu so it moves with it
        function w.toSaved(p) return p end
        function w.fromSaved(s) return s end
        function w.place(x, y, follow)   -- x, y = wanted top-left in GUI space; follow = tied to the menu: never pushed back onto the screen
            local vp, sz, a = O.gui.AbsoluteSize, win.AbsoluteSize, win.AnchorPoint
            if not follow then x = clamp(x, 0, math.max(vp.X - sz.X, 0)); y = clamp(y, 0, math.max(vp.Y - sz.Y, 0)) end
            win.Position = UDim2.fromOffset(math.floor(x + a.X * sz.X), math.floor(y + a.Y * sz.Y))
        end
        function w.dock() return (w.dockKey and ZONE_ID[Values[w.dockKey]]) or "" end
        function w.setDock(id) if w.dockKey then Values[w.dockKey] = ZONE_LABEL[id] or "Free" end end
        local off = Vector2.zero
        local function begin(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 and O.canDrag() then
                w.dragging = true; off = mouse() - w.guiPos()
                if #w.zones > 0 then showGhosts(w) end
            end
        end
        track(handle.InputBegan:Connect(begin))
        -- a window may show different faces (e.g. Keybinds minimal / detailed), each with its own grip: any of them drags it
        function w.attach(h, g) w.extra = w.extra or {}; w.extra[#w.extra + 1] = { h, g }; track(h.InputBegan:Connect(begin)) end
        track(UIS.InputChanged:Connect(function(i)
            if w.dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
                local p = mouse() - off
                w.place(p.X, p.Y)
                local z = pickZone(w, w.guiPos())
                if z ~= w.hover then w.hover = z; hiliteGhost(z) end
            end
        end))
        track(UIS.InputEnded:Connect(function(i)
            if w.dragging and i.UserInputType == Enum.UserInputType.MouseButton1 then
                w.dragging = false
                hideGhosts()
                if w.hover then
                    w.setDock(w.hover); w.saved = nil; Values["Overlay/Pos/" .. key] = ""
                else
                    w.setDock("")
                    local p = w.toSaved(w.guiPos())
                    w.saved = Vector2.new(math.floor(p.X), math.floor(p.Y))
                    Values["Overlay/Pos/" .. key] = w.saved.X .. "," .. w.saved.Y
                end
                w.hover = nil
                if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
            end
        end))
        return w
    end
    -- the owner calls this every update; dx, dy = default top-left (GUI space). Docked -> follows the menu, else saved, else default.
    function O.at(w, dx, dy)
        if w.dragging then return end
        local sz = w.win.AbsoluteSize
        local d = w.dock()
        local p, follow
        if d ~= "" and table.find(w.zones, d) then p, follow = zonePose(d, sz), true          -- docked: goes wherever the menu goes
        elseif w.saved then p, follow = w.fromSaved(w.saved), w.relative                       -- relative to the menu (preview) also follows
        else p = Vector2.new(dx, dy) end
        w.place(p.X, p.Y, follow)
    end
    -- called by the menu in the same instant it moves: docked windows are re-placed right then (no one-frame lag)
    function O.sync()
        if not (ENV.EXORA and ENV.EXORA.Win) then return end
        for _, w in ipairs(O.wins) do
            if not w.dragging and w.dock() ~= "" then O.at(w, 0, 0) end
        end
    end
    function O.resetWins()
        for _, w in ipairs(O.wins) do
            w.saved = nil; Values["Overlay/Pos/" .. w.key] = ""
            if w.dockKey then Values[w.dockKey] = w.defDock end
        end
        if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
    end
    local gacc = 0
    track(RunService.Heartbeat:Connect(function(dt)
        gacc = gacc + dt
        if gacc < 0.12 then return end
        gacc = 0
        local on = O.canDrag()
        for _, w in ipairs(O.wins) do
            w.handle.Active = on
            if w.grip then w.grip.Visible = on end
            for _, x in ipairs(w.extra or {}) do x[1].Active = on; if x[2] then x[2].Visible = on end end
        end
    end))
    ENV.EXORA_OV = O
end

local function neonRadius(host)
    local c = host:FindFirstChildOfClass("UICorner")
    if not c then return 3 end
    if c.CornerRadius.Scale > 0 then
        local a = host.AbsoluteSize
        local mn = math.min(a.X, a.Y) / UI
        if mn <= 0 then mn = math.min(host.Size.X.Offset, host.Size.Y.Offset) end

        return math.max(math.min(mn * c.CornerRadius.Scale, mn / 2), 1)
    end
    local mn = math.min(host.AbsoluteSize.X, host.AbsoluteSize.Y) / UI
    if mn <= 0 then mn = math.min(host.Size.X.Offset, host.Size.Y.Offset) end
    local r = c.CornerRadius.Offset
    if mn > 0 then r = math.min(r, mn / 2) end
    return math.max(r, 1)
end
local function neonFromStroke(st)
    if not st.Parent or st:GetAttribute("neon") then return end
    local host = st.Parent
    if not host:IsA("GuiObject") then return end
    local isText = host:IsA("TextLabel") or host:IsA("TextButton") or host:IsA("TextBox")
    if isText and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual and host.Text ~= "" then return end

    if host.ClipsDescendants or host:FindFirstChildOfClass("UIPadding") then return end
    st:SetAttribute("neon", true)

    if isText then st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end

    local corner_ = host:FindFirstChildOfClass("UICorner")
    local LAYERS = { { 2.5, 0.38 }, { 4.5, 0.17 }, { 7, 0.07 } }
    -- rows and the controls inside them are by far the most numerous strokes (dozens per tab): one soft layer there instead of three
    -- (a third of the instances to build on every tab switch and a third of the strokes to draw every frame)
    if host:FindFirstAncestor("Content") then LAYERS = { { 3.5, 0.3 } } end
    local holder = Instance.new("Frame")
    holder.Name = "Neon"; holder.BackgroundTransparency = 1; holder.BorderSizePixel = 0
    holder.Size = UDim2.fromScale(1, 1); holder.ZIndex = host.ZIndex
    local layers = {}
    for i, L in ipairs(LAYERS) do
        local f = Instance.new("Frame")
        f.BackgroundTransparency = 1; f.BorderSizePixel = 0; f.Size = UDim2.fromScale(1, 1); f.ZIndex = host.ZIndex
        if corner_ then corner_:Clone().Parent = f end
        local s = Instance.new("UIStroke")
        s.Thickness = L[1]; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s:SetAttribute("neon", true)
        local g = Instance.new("UIGradient"); g.Parent = s
        s.Parent = f; f.Parent = holder
        layers[i] = { s = s, g = g, a = L[2] }
    end

    local dotImg
    if A.neondot then
        dotImg = Instance.new("ImageLabel")
        dotImg.Name = "NeonDot"; dotImg.BackgroundTransparency = 1; dotImg.BorderSizePixel = 0
        dotImg.Image = A.neondot; dotImg.ScaleType = Enum.ScaleType.Stretch; dotImg.ZIndex = host.ZIndex
        dotImg.AnchorPoint = Vector2.new(0.5, 0.5); dotImg.Position = UDim2.fromScale(0.5, 0.5)
        dotImg.Size = UDim2.fromScale(128 / 48, 128 / 48); dotImg.Visible = false
    end
    local function fit()
        local a = host.AbsoluteSize / UI
        local roundDot = dotImg and neonRadius(host) <= 7 and math.abs(a.X - a.Y) < 2 and a.X > 0
        holder.Visible = not roundDot
        if dotImg then dotImg.Visible = roundDot and true or false end
    end
    local function sync()
        if not holder.Parent then return end
        local sg = st:FindFirstChildOfClass("UIGradient")
        for _, L in ipairs(layers) do
            L.s.Color = st.Color
            L.s.Transparency = 1 - L.a * (1 - st.Transparency)
            if sg then
                L.g.Transparency, L.g.Rotation, L.g.Color, L.g.Offset = sg.Transparency, sg.Rotation, sg.Color, sg.Offset
            end
        end
        if dotImg then dotImg.ImageColor3 = st.Color; dotImg.ImageTransparency = st.Transparency end
    end
    holder.Parent = host
    if dotImg then dotImg.Parent = host end

    if corner_ then
        corner_:GetPropertyChangedSignal("CornerRadius"):Connect(function()
            for _, f in ipairs(holder:GetChildren()) do
                local c = f:FindFirstChildOfClass("UICorner")
                if c then c.CornerRadius = corner_.CornerRadius end
            end
        end)
    end
    fit(); sync()
    st.Changed:Connect(sync)
    local function watchGrad(c) if c:IsA("UIGradient") then c.Changed:Connect(sync); sync() end end
    st.ChildAdded:Connect(watchGrad)
    for _, c in ipairs(st:GetChildren()) do watchGrad(c) end
    host:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

local function mousePos() return UIS:GetMouseLocation() + gui.AbsolutePosition end
local function toGui(v) return v - gui.AbsolutePosition end

gui.DescendantAdded:Connect(function(d)
    if d:IsA("UIStroke") then task.defer(neonFromStroke, d) end
end)

local viewport = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
if not winTL then winTL = Vector2.new(math.floor((viewport.X - W * UI) / 2), math.floor((viewport.Y - H * UI) / 2)) end

local Root = new("Frame", { Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1,
    Size = UDim2.fromOffset(W, H) }, gui)
local Scale = new("UIScale", { Scale = 0.9 * UI }, Root)
local function applyWindow()

    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
    winTL = Vector2.new(clamp(winTL.X, 60 - W * UI, vp.X - 60), clamp(winTL.Y, 0, vp.Y - 60))
    Root.Size = UDim2.fromOffset(W, H)
    Root.Position = UDim2.fromOffset(winTL.X + W * UI / 2, winTL.Y + H * UI / 2)
    if ENV.EXORA_OV and ENV.EXORA_OV.sync then ENV.EXORA_OV.sync() end   -- windows docked to the menu move with it, same instant
end
applyWindow()

local Overlay = new("Frame", { Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, gui)

if A.shadow then
    local sh = new("ImageLabel", { BackgroundTransparency = 1, Image = A.shadow, ImageColor3 = Color3.new(0, 0, 0),
        ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(100, 100, 156, 156),
        Size = UDim2.new(1, 128, 1, 128), Position = UDim2.fromOffset(-64, -52), ZIndex = 0 }, Root)
    reg(sh, "ImageTransparency", "shadowT")
end

local Panel = new("Frame", { Name = "Panel", Size = UDim2.fromScale(1, 1), Active = true, ZIndex = 1, BackgroundTransparency = 1 }, Root)
corner(Panel, 22)
do
    local s = new("UIStroke", { Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Panel)
    reg(s, "Color", "panelStroke"); reg(s, "Transparency", "panelStrokeT")

    new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1)),
        Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.18, 0.86),
        NumberSequenceKeypoint.new(0.4, 0.95), NumberSequenceKeypoint.new(1, 0.97) }), Rotation = 45 }, s)
end
local Fx = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 1 }, Panel)
corner(Fx, 22)
local Tint = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, Fx)
corner(Tint, 22)
reg(Tint, "BackgroundColor3", "tint"); reg(Tint, "BackgroundTransparency", "tintT")

new("UIGradient", {
    Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C(255, 255, 255)), ColorSequenceKeypoint.new(1, C(150, 150, 150)) }),
    Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) }),
    Rotation = 90 }, Tint)
if A.grain then
    local g = new("ImageLabel", { BackgroundTransparency = 1, Image = A.grain, ScaleType = Enum.ScaleType.Tile,
        TileSize = UDim2.fromOffset(256, 256), Size = UDim2.fromScale(1, 1), ImageColor3 = Color3.new(1, 1, 1), ZIndex = 3 }, Fx)
    corner(g, 22)
    reg(g, "ImageTransparency", "grainT")
end
if A.glow then
    local bg = new("ImageLabel", { BackgroundTransparency = 1, Image = A.glow, AnchorPoint = Vector2.new(0.5, 1), Rotation = 180,
        Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0.55, 0, 0.3, 0), ImageColor3 = Color3.new(1, 1, 1), ZIndex = 3 }, Fx)
    corner(bg, 22)
    reg(bg, "ImageTransparency", "glowT")
    local g = new("ImageLabel", { BackgroundTransparency = 1, Image = A.glow, AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0.9, 0), ImageColor3 = Color3.new(1, 1, 1), ZIndex = 3 }, Fx)
    corner(g, 22)
    reg(g, "ImageTransparency", "glowT")
end

local contentTopExtra = 0
local ContentFx = new("CanvasGroup", { Name = "ContentFx", BackgroundTransparency = 1, ZIndex = 3 }, Root)
local FADE_H, FADE_TOP = 46, 30
local Content
local ContentFade = new("UIGradient", { Rotation = 90 }, ContentFx)
local function updateContentFade()
    local h = ContentFx.AbsoluteSize.Y
    if h <= 0 then return end
    local f = math.clamp(FADE_H * UI / h, 0, 0.45)

    local s = Content and math.clamp(Content.CanvasPosition.Y / (24 * UI), 0, 1) or 0
    local top
    if contentTopExtra > 0 then
        local a = math.clamp((contentTopExtra - 4) * UI / h, 0.001, 0.6)
        local b = math.clamp((contentTopExtra + 10) * UI / h, a + 0.002, 0.7)
        top = { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(a, 1),
            NumberSequenceKeypoint.new(a + (b - a) * 0.5, 0.55), NumberSequenceKeypoint.new(b, 0) }
    else
        local ft = math.clamp(FADE_TOP * UI / h, 0, 0.4)
        top = { NumberSequenceKeypoint.new(0, s), NumberSequenceKeypoint.new(ft * 0.2, s * 0.72),
            NumberSequenceKeypoint.new(ft * 0.55, s * 0.3), NumberSequenceKeypoint.new(ft, 0) }
    end
    local keys = {}
    for _, k in ipairs(top) do keys[#keys + 1] = k end
    keys[#keys + 1] = NumberSequenceKeypoint.new(1 - f, 0)
    keys[#keys + 1] = NumberSequenceKeypoint.new(1 - f * 0.55, 0.3)
    keys[#keys + 1] = NumberSequenceKeypoint.new(1 - f * 0.2, 0.72)
    keys[#keys + 1] = NumberSequenceKeypoint.new(1, 1)
    ContentFade.Transparency = NumberSequence.new(keys)
end
ContentFx:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateContentFade)
Content = new("ScrollingFrame", {
    Name = "Content", BackgroundTransparency = 1, Active = true, ScrollBarThickness = 3, ZIndex = 3,
    Size = UDim2.fromScale(1, 1),
    ScrollBarImageTransparency = 0.25, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
    BottomImage = "", MidImage = "rbxasset://textures/ui/Scroll/scroll-middle.png", TopImage = "",
    ElasticBehavior = Enum.ElasticBehavior.Never,
}, ContentFx)
reg(Content, "ScrollBarImageColor3", "accent")
Content:GetPropertyChangedSignal("CanvasPosition"):Connect(updateContentFade)
task.defer(updateContentFade)

local ColL = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(100, 0) }, Content)
local ColR = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(100, 0) }, Content)
for _, c in ipairs({ ColL, ColR }) do
    new("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, c)
end
local Empty = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Text = "No settings found",
    TextSize = 13, Visible = false }, Content)
setFont(Empty); reg(Empty, "TextColor3", "sub")

local REFL_H = 18

local FadeBottom = new("Frame", { Name = "FadeBottom", BorderSizePixel = 0, ZIndex = 4, Size = UDim2.fromOffset(100, 10) }, Root)
reg(FadeBottom, "BackgroundColor3", "tint")
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.5) }) }, FadeBottom)
local Reflect = new("Frame", { Name = "Reflection", BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2,
    Size = UDim2.fromOffset(100, REFL_H) }, Root)

REFL_H = 0
FadeBottom.Visible, Reflect.Visible = false, false
local ghosts = {}
for i, col in ipairs({ ColL, ColR }) do
    local gslot = new("Frame", { Name = "Reflection", BackgroundTransparency = 1, ClipsDescendants = true,
        Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 100000 }, col)
    local gcard = new("CanvasGroup", { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, -3),
        GroupTransparency = 0.62, ZIndex = 2 }, gslot)
    corner(gcard, 9); reg(gcard, "BackgroundColor3", "row")

    local haze = new("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = NEON, ZIndex = 2 }, gcard)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, haze)

    local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 0.25,
        Visible = false, ZIndex = 3 }, gcard)
    corner(dot)
    local bar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(40, 3), BackgroundTransparency = 0.35,
        Visible = false, ZIndex = 3 }, gcard)
    corner(bar)

    local box = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(60, 20), BackgroundTransparency = 0.2,
        Visible = false, ZIndex = 3 }, gcard)
    corner(box, 8)
    local boxRim = new("UIStroke", { Thickness = 1, Color = NEON, Transparency = 0.5 }, box)
    boxRim:SetAttribute("neon", true)

    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) }) }, gcard)
    ghosts[i] = { slot = gslot, card = gcard, dot = dot, bar = bar, box = box }
end

local function relayoutColumns()
    local cw = Content.AbsoluteSize.X / UI - 10
    if cw <= 10 then return end
    local lh, rh = ColL.AbsoluteSize.Y / UI, ColR.AbsoluteSize.Y / UI

    local P = 10
    local PT = P + contentTopExtra
    cw = cw - P * 2
    if cw >= 400 then
        local GX = 16
        local w = math.floor((cw - GX) / 2)
        ColL.Size = UDim2.fromOffset(w, 0); ColR.Size = UDim2.fromOffset(w, 0)
        ColL.Position = UDim2.fromOffset(P, PT); ColR.Position = UDim2.fromOffset(P + w + GX, PT)
        Content.CanvasSize = UDim2.fromOffset(0, math.max(lh, rh) + 6 + P * 2 + FADE_H - 10 + contentTopExtra)
    else
        ColL.Size = UDim2.fromOffset(cw, 0); ColR.Size = UDim2.fromOffset(cw, 0)
        ColL.Position = UDim2.fromOffset(P, PT)
        ColR.Position = UDim2.fromOffset(P, PT + lh + (lh > 0 and 7 or 0))
        Content.CanvasSize = UDim2.fromOffset(0, lh + rh + 14 + P * 2 + FADE_H - 10 + contentTopExtra)
    end
end
track(Content:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayoutColumns))
track(ColL:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayoutColumns))
track(ColR:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayoutColumns))

local FALLBACK = { gamepad = "◉", crosshair = "⊕", scan = "▣", radar = "◎", rocket = "▲", gear = "✲", search = "⌕",
    moon = "☾", sun = "☀", chevron = "⌄", check = "✓", logo = "✦", grip = "⋮", resize = "◢", close = "✕", exora = "✦" }

local function icon(parent, name, px, token)
    local o, prop
    if A[name] then
        o = new("ImageLabel", { BackgroundTransparency = 1, Image = A[name], Size = UDim2.fromOffset(px, px) }, parent)
        prop = "ImageColor3"
    else
        o = new("TextLabel", { BackgroundTransparency = 1, Text = FALLBACK[name] or "?", TextSize = px, Size = UDim2.fromOffset(px, px) }, parent)
        setFont(o, Enum.FontWeight.Bold)
        prop = "TextColor3"
    end
    o.AnchorPoint = Vector2.new(0.5, 0.5)
    if token then reg(o, prop, token) end
    return o, prop
end
if ENV.EXORA_OV then ENV.EXORA_OV.icon = icon end

local iconTok = setmetatable({}, { __mode = "k" })
local function playIcon(name, ic)
    if not AnimOn or not ic or not ic.Parent then return end
    local tok = (iconTok[ic] or 0) + 1
    iconTok[ic] = tok
    local us = ic:FindFirstChild("IcS") or new("UIScale", { Name = "IcS", Scale = 1 }, ic)
    local function alive() return iconTok[ic] == tok and ic.Parent ~= nil end
    local function step(rot, sc, t, style)
        if alive() then
            tw(ic, { Rotation = rot }, t, style or Enum.EasingStyle.Quad)
            tw(us, { Scale = sc }, t, style or Enum.EasingStyle.Quad)
        end
    end
    local function rest()
        if alive() then
            ic.Rotation = 0
            tw(us, { Scale = 1 }, 0.18, Enum.EasingStyle.Back)
        end
    end
    task.spawn(function()
        if name == "gamepad" then
            step(-16, 1.18, 0.08); task.wait(0.08)
            step(14, 1.18, 0.08); task.wait(0.08)
            step(-8, 1.1, 0.07); task.wait(0.07)
            step(0, 1, 0.22, Enum.EasingStyle.Back)
        elseif name == "crosshair" then
            ic.Rotation = 0
            step(360, 1.25, 0.65, Enum.EasingStyle.Quint); task.wait(0.66)
            rest()
        elseif name == "scan" then
            step(0, 0.7, 0.1); task.wait(0.1)
            step(0, 1.32, 0.16, Enum.EasingStyle.Back); task.wait(0.16)
            step(0, 1, 0.2, Enum.EasingStyle.Back)
        elseif name == "radar" then
            step(0, 1.38, 0.12); task.wait(0.12)
            step(0, 0.85, 0.1); task.wait(0.1)
            step(0, 1, 0.22, Enum.EasingStyle.Back)
        elseif name == "rocket" then
            step(-32, 1.28, 0.12); task.wait(0.12)
            step(14, 1.1, 0.14); task.wait(0.14)
            step(-5, 1.05, 0.1); task.wait(0.1)
            step(0, 1, 0.22, Enum.EasingStyle.Back)
        elseif name == "gear" then
            ic.Rotation = 0
            step(360, 1.2, 0.8, Enum.EasingStyle.Quint); task.wait(0.81)
            rest()
        elseif name == "search" then
            step(-28, 1.4, 0.12); task.wait(0.12)
            step(10, 1.2, 0.12); task.wait(0.12)
            step(0, 1, 0.25, Enum.EasingStyle.Back)
        else
            step(0, 1.25, 0.1); task.wait(0.1)
            step(0, 1, 0.2, Enum.EasingStyle.Back)
        end
    end)
end

local tips = {}
local function tip(obj, text, side)
    tips[#tips + 1] = { obj = obj, text = text, side = side or "top" }
end

local Tip = new("Frame", { Visible = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), ZIndex = 60 }, Overlay)
corner(Tip, 7); reg(Tip, "BackgroundColor3", "popup"); reg(Tip, "BackgroundTransparency", "popupT")
do
    local s = new("UIStroke", { Thickness = 1 }, Tip); reg(s, "Color", "ctrlStroke"); reg(s, "Transparency", "ctrlStrokeT")
    new("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, Tip)
end
local TipScale = new("UIScale", { Scale = UI }, Tip)
local TipLabel = new("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), TextSize = 11, ZIndex = 61 }, Tip)
setFont(TipLabel); reg(TipLabel, "TextColor3", "text")

local rowsList = {}
local syncDeps   -- adds / removes rows whose master toggle changed (defined after renderContent)
local popup, popupBtn = nil, nil
local sliderDrag = nil
local listening = nil
local dragState, resizeState, moveState = nil, nil, nil

local function fire(spec)
    local v = Values[spec.key]
    if spec.cb then task.spawn(spec.cb, v) end
    local l = Listeners[spec.key]
    if l then for _, fn in ipairs(l) do task.spawn(fn, v) end end
    if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
end

local function closePopup()
    if popup then
        local p = popup
        popup, popupBtn = nil, nil
        tw(p, { Size = UDim2.fromOffset(p.Size.X.Offset, 0) }, 0.15)
        task.delay(0.16, function() p:Destroy() end)
    end
end

local function openDrop(btn, spec, onPick)
    closePopup()
    local abs, sz = toGui(btn.AbsolutePosition), btn.AbsoluteSize
    local n = #spec.o
    local hgt = n * 24 + 8
    local pw = sz.X / UI + 10
    local px = abs.X - 10 * UI
    local desc = spec.desc
    if desc then   -- key-mode picker: wider, each option carries a one-line description, right-aligned under the key button
        pw = 214; hgt = n * 28 + 8
        px = abs.X + sz.Y * 0 + sz.X - pw * UI + 4 * UI
    end
    -- long lists (skins, ...) show 10 rows and scroll
    local fullH = hgt
    local scroll = (not desc) and n > 10
    if scroll then hgt = 10 * 24 + 8 end
    local y = abs.Y + sz.Y + 5 * UI
    if y + hgt * UI > (gui.AbsoluteSize.Y - 10) then y = abs.Y - hgt * UI - 5 * UI end
    local p = new(scroll and "ScrollingFrame" or "Frame", { Position = UDim2.fromOffset(px, y), Size = UDim2.fromOffset(pw, 0),
        ClipsDescendants = true, ZIndex = 70 }, Overlay)
    if scroll then p.CanvasSize, p.ScrollBarThickness, p.BorderSizePixel, p.ScrollingDirection = UDim2.fromOffset(0, fullH), 3, 0, Enum.ScrollingDirection.Y end
    new("UIScale", { Scale = UI }, p)
    corner(p, 9); reg(p, "BackgroundColor3", "popup"); reg(p, "BackgroundTransparency", "popupT")
    local s = new("UIStroke", { Thickness = 1 }, p); reg(s, "Color", "ctrlStroke"); reg(s, "Transparency", "ctrlStrokeT")
    local rowH = desc and 28 or 24
    for i, opt in ipairs(spec.o) do
        local b = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, rowH - 2), Position = UDim2.fromOffset(4, 4 + (i - 1) * rowH),
            Text = opt, TextSize = 12, ZIndex = 71, TextXAlignment = Enum.TextXAlignment.Left }, p)
        new("UIPadding", { PaddingLeft = UDim.new(0, desc and 20 or 8) }, b)
        corner(b, 6); setFont(b)
        local sel = (Values[spec.key] == opt)
        reg(b, "TextColor3", sel and "text" or "sub")
        local dl, dot
        if desc then
            dl = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(1, -52, 0, 14),
                Text = desc[opt] or "", TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 72 }, b)
            setFont(dl); reg(dl, "TextColor3", "sub")
            dot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -12, 0.5, 0), Size = UDim2.fromOffset(5, 5), ZIndex = 72,
                BackgroundTransparency = sel and 0 or 1 }, b)
            corner(dot); reg(dot, "BackgroundColor3", "purple")
        end
        track(b.MouseEnter:Connect(function() b.BackgroundColor3 = THEMES[mode].tabOn; tw(b, { BackgroundTransparency = THEMES[mode].tabOnT }, 0.1) end))
        track(b.MouseLeave:Connect(function() tw(b, { BackgroundTransparency = 1 }, 0.1) end))
        track(b.MouseButton1Click:Connect(function() onPick(opt); closePopup() end))

        b.TextTransparency = 1
        if dl then dl.TextTransparency = 1 end
        b.Position = UDim2.fromOffset(4, 4 + (i - 1) * rowH - 4)
        task.delay(0.04 + i * 0.03, function()
            if b.Parent then
                tw(b, { TextTransparency = 0, Position = UDim2.fromOffset(4, 4 + (i - 1) * rowH) }, 0.22)
                if dl then tw(dl, { TextTransparency = 0.1 }, 0.22) end
            end
        end)
    end
    popup, popupBtn = p, btn
    tw(p, { Size = UDim2.fromOffset(pw, hgt) }, 0.22)
end

-- colour picker popup: saturation / value square, hue bar and a hex field. Values[spec.key] is stored as "#RRGGBB".
local function openPicker(btn, spec, onChange)
    closePopup()
    local abs, sz = toGui(btn.AbsolutePosition), btn.AbsoluteSize
    local pw, hgt = 172, 178
    local px = abs.X + sz.X - pw * UI
    local y = abs.Y + sz.Y + 5 * UI
    if y + hgt * UI > (gui.AbsoluteSize.Y - 10) then y = abs.Y - hgt * UI - 5 * UI end
    -- Active = true: the popup swallows the click, otherwise it falls through to the menu panel under it and drags the whole window
    local p = new("Frame", { Position = UDim2.fromOffset(px, y), Size = UDim2.fromOffset(pw, 0), ClipsDescendants = true, ZIndex = 70, Active = true }, Overlay)
    new("UIScale", { Scale = UI }, p)
    corner(p, 9); reg(p, "BackgroundColor3", "popup"); reg(p, "BackgroundTransparency", "popupT")
    local ps = new("UIStroke", { Thickness = 1 }, p); reg(ps, "Color", "ctrlStroke"); reg(ps, "Transparency", "ctrlStrokeT")

    local cur = colorFrom(Values[spec.key])
    local h, sat, val = cur:ToHSV()

    local sv = new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(152, 106), ZIndex = 71,
        BackgroundColor3 = Color3.fromHSV(h, 1, 1), BorderSizePixel = 0, Active = true }, p)
    corner(sv, 6)
    local white = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 72 }, sv)
    corner(white, 6)
    new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, white)
    local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 73 }, sv)
    corner(black, 6)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) }, black)
    local svMark = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(sat, 1 - val), Size = UDim2.fromOffset(11, 11),
        BackgroundTransparency = 1, ZIndex = 75 }, sv)
    corner(svMark); new("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }, svMark)

    local hue = new("Frame", { Position = UDim2.fromOffset(10, 124), Size = UDim2.fromOffset(152, 10), ZIndex = 71,
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Active = true }, p)
    corner(hue, 5)
    new("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
        ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)), ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
        ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)), ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
        ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)) }) }, hue)
    local hueMark = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(h, 0, 0.5, 0), Size = UDim2.fromOffset(6, 16),
        BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 72 }, hue)
    corner(hueMark, 3); new("UIStroke", { Thickness = 1, Color = Color3.new(0, 0, 0), Transparency = 0.4 }, hueMark)

    local box = new("TextBox", { Position = UDim2.fromOffset(10, 144), Size = UDim2.fromOffset(100, 24), ZIndex = 71, Text = hexOf(cur),
        TextSize = 11, ClearTextOnFocus = false, PlaceholderText = "#RRGGBB" }, p)
    corner(box, 6); reg(box, "BackgroundColor3", "ctrl"); reg(box, "BackgroundTransparency", "ctrlT"); setFont(box); reg(box, "TextColor3", "text")
    local prev = new("Frame", { Position = UDim2.fromOffset(118, 144), Size = UDim2.fromOffset(44, 24), ZIndex = 71, BackgroundColor3 = cur }, p)
    corner(prev, 6); new("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.8 }, prev)

    local function apply(fromBox)
        local c = Color3.fromHSV(h, sat, val)
        Values[spec.key] = hexOf(c)
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svMark.Position, hueMark.Position, prev.BackgroundColor3 = UDim2.fromScale(sat, 1 - val), UDim2.new(h, 0, 0.5, 0), c
        if not fromBox then box.Text = hexOf(c) end
        onChange(c)
    end
    local function dragSV(x, y)
        local ap, as = sv.AbsolutePosition, sv.AbsoluteSize
        sat = clamp((x - ap.X) / math.max(as.X, 1), 0, 1); val = 1 - clamp((y - ap.Y) / math.max(as.Y, 1), 0, 1); apply()
    end
    local function dragHue(x)
        local ap, as = hue.AbsolutePosition, hue.AbsoluteSize
        h = clamp((x - ap.X) / math.max(as.X, 1), 0, 0.9999); apply()
    end
    track(sv.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then sliderDrag = { move = dragSV, spec = spec }; local m = mousePos(); dragSV(m.X, m.Y) end
    end))
    track(hue.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then sliderDrag = { move = dragHue, spec = spec }; dragHue(mousePos().X) end
    end))
    track(box.FocusLost:Connect(function()
        local txt = box.Text:gsub("%s", "")
        if txt:sub(1, 1) ~= "#" then txt = "#" .. txt end
        local ok, c = pcall(Color3.fromHex, txt)
        if ok and c then h, sat, val = c:ToHSV(); apply(true); box.Text = hexOf(c); fire(spec) else box.Text = hexOf(Color3.fromHSV(h, sat, val)) end
    end))
    popup, popupBtn = p, btn
    tw(p, { Size = UDim2.fromOffset(pw, hgt) }, 0.22)
end

local function hoverRow(r, on)
    if r.flat then return end
    local th = THEMES[mode]
    tw(r.body, { BackgroundTransparency = on and math.max(th.rowT - 0.12, 0) or th.rowT }, 0.2)
    local g = (on and AnimOn) and 3 or 0
    local pos, size = UDim2.fromOffset(-g, -g / 2), UDim2.new(1, g * 2, 1, g)
    tw(r.body, { Position = pos, Size = size }, 0.18)
    tw(r.border, { Position = pos, Size = size }, 0.18)
    r.slot.ZIndex = on and 5 or 1
    if on and AnimOn and not r.sheen and r.mkSheen and r.body.Parent then r.sheen = r.mkSheen() end   -- made on the first hover
    if on and r.sheen and AnimOn then

        local SWEEP = 1.6
        r.sheen.Position = UDim2.new(-0.8, 0, 0, 0)
        r.sheen.BackgroundTransparency = th.sheenT
        tw(r.sheen, { Position = UDim2.new(1.1, 0, 0, 0) }, SWEEP, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        local id = tick(); r.sheenId = id
        task.delay(SWEEP, function() if r.sheenId == id and r.sheen.Parent then r.sheen.BackgroundTransparency = 1 end end)
    end
end

local function mouseKeyName(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.MouseButton1 then return "Mouse 1" end
    if t == Enum.UserInputType.MouseButton2 then return "Mouse 2" end
    if t == Enum.UserInputType.MouseButton3 then return "Mouse 3" end
    return nil
end

local FADE_PROPS = {
    TextLabel = { "TextTransparency", "BackgroundTransparency", "TextStrokeTransparency" },
    TextButton = { "TextTransparency", "BackgroundTransparency" },
    TextBox = { "TextTransparency", "BackgroundTransparency" },
    ImageLabel = { "ImageTransparency", "BackgroundTransparency" },
    ImageButton = { "ImageTransparency", "BackgroundTransparency" },
    Frame = { "BackgroundTransparency" },
    UIStroke = { "Transparency" },
}
local function eachFadeable(root, fn, skip)
    local list = root:GetDescendants()
    list[#list + 1] = root
    for _, d in ipairs(list) do
        local props = FADE_PROPS[d.ClassName]
        if props and not (skip and skip[d]) then
            for _, p in ipairs(props) do fn(d, p) end
        end
    end
end

local function fadeOut(root, t, delay)
    if not AnimOn then return end
    task.delay(delay or 0, function()
        if not root.Parent then return end
        eachFadeable(root, function(d, p) if d[p] < 1 then tw(d, { [p] = 1 }, t, Enum.EasingStyle.Sine) end end)
    end)
end

local function fadeIn(root, t, delay, skip)
    if not AnimOn then return end
    local saved = {}
    eachFadeable(root, function(d, p) if d[p] < 1 then saved[#saved + 1] = { d, p, d[p] }; d[p] = 1 end end, skip)
    task.delay(delay or 0, function()
        for _, s in ipairs(saved) do
            if s[1].Parent then tw(s[1], { [s[2]] = s[3] }, t, Enum.EasingStyle.Sine) end
        end
    end)
end

-- Contributes tab helpers. Opening the tab used to start ~60 file reads / asset loads at once; now logos go through ONE queue
-- (a few per second, results remembered for the whole session) and the Roblox avatars are cached too.
local CONTRIB = { cache = {}, queue = {}, running = false, dirs = false, acc = {}, headOk = true }   -- headOk: test whether the real head draws after PreloadAsync
local function contribLoad(slug)
    if not (writefile and getcustomasset and isfile) then return nil end
    if not CONTRIB.dirs then
        CONTRIB.dirs = true
        pcall(function()
            for _, d in ipairs({ "EXORA", "EXORA/assets", "EXORA/assets/contrib_v2" }) do if not isfolder(d) then makefolder(d) end end
        end)
    end
    local path = "EXORA/assets/contrib_v2/" .. slug .. ".png"
    local have = false
    pcall(function() have = isfile(path) end)
    if not have then
        local okd, d = pcall(game.HttpGet, game, BASE .. "assets/contrib/" .. slug .. ".png")
        if (not okd or type(d) ~= "string" or d:sub(2, 4) ~= "PNG") and BASE ~= OFFICIAL then
            okd, d = pcall(game.HttpGet, game, OFFICIAL .. "assets/contrib/" .. slug .. ".png")
        end
        if okd and type(d) == "string" and d:sub(2, 4) == "PNG" then pcall(writefile, path, d); have = true end
    end
    if not have then return nil end
    local ok, src = pcall(getcustomasset, path)
    return ok and src or nil
end
-- user ids and the built character models are remembered: reopening the tab must not ask the web / rebuild the avatar again (that was the hitch)
CONTRIB.uids, CONTRIB.tpl = {}, {}
function CONTRIB.uid(name)
    local id = CONTRIB.uids[name]
    if id then return id end
    local ok, v = pcall(function() return Players:GetUserIdFromNameAsync(name) end)
    if ok and v then CONTRIB.uids[name] = v; return v end
    return nil
end
-- Start-up (the loader window is still up, a long frame does not matter there): fetch the owners' avatars once, so opening
-- Contributes later only clones them.
task.spawn(function()
    task.wait(0.5)
    for _, s in ipairs(FLAT) do
        if s.roblox and s.sit then
            local uid = CONTRIB.uid(s.roblox)
            if uid and not CONTRIB.tpl[uid] then
                local ok, m = pcall(function() return Players:CreateHumanoidModelFromUserId(uid) end)
                if ok and m and not CONTRIB.tpl[uid] then CONTRIB.tpl[uid] = { m = m, t = os.clock() } end
            end
        end
    end
end)
function CONTRIB.get(slug, cb)
    local hit = CONTRIB.cache[slug]
    if hit then if hit ~= true then cb(hit) end return end   -- true = tried and failed
    CONTRIB.queue[#CONTRIB.queue + 1] = { slug = slug, cb = cb }
    if CONTRIB.running then return end
    CONTRIB.running = true
    task.spawn(function()
        while #CONTRIB.queue > 0 do
            local item = table.remove(CONTRIB.queue, 1)
            local src = CONTRIB.cache[item.slug]
            if src == nil then src = contribLoad(item.slug) or true; CONTRIB.cache[item.slug] = src end
            if src ~= true then pcall(item.cb, src) end
            task.wait(0.04)   -- spread the work over frames
        end
        CONTRIB.running = false
    end)
end

local function buildRow(spec, parent, order)
    local slot = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, spec.h or 28), LayoutOrder = order }, parent)

    local body = new("Frame", { Size = UDim2.fromScale(1, 1), ClipsDescendants = true }, slot)
    corner(body, 9)
    local flat = spec.header or spec.spacer   -- section header / spacer: no card, no border, no hover
    if not flat then reg(body, "BackgroundColor3", "row"); reg(body, "BackgroundTransparency", "rowT") end
    body.BackgroundTransparency = 1

    -- the light sweep needs a CanvasGroup (costly): skipped for the many plain text cards of the Contributes tab and for flat rows
    -- A CanvasGroup per row was the single most expensive thing to create on a tab switch, so it is only made when the row is
    -- hovered for the first time (hoverRow calls mkSheen).
    local sheen
    local mkSheen
    if not (flat or spec.t == "label") then
        function mkSheen()
            local sheenClip = new("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 8 }, body)
            corner(sheenClip, 9)
            local s = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1,
                Size = UDim2.new(0.7, 0, 1, 0), Position = UDim2.new(-0.8, 0, 0, 0), ZIndex = 8 }, sheenClip)
            new("UIGradient", { Rotation = 18, Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.28, 1), NumberSequenceKeypoint.new(0.44, 0.8),
                NumberSequenceKeypoint.new(0.5, 0.68), NumberSequenceKeypoint.new(0.56, 0.8), NumberSequenceKeypoint.new(0.72, 1),
                NumberSequenceKeypoint.new(1, 1) }) }, s)
            return s
        end
    end
    local border = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9 }, slot)
    corner(border, 9)
    local st = new("UIStroke", { Thickness = 1, Transparency = 1 }, border)
    local ir = iridescent(st, 0, 0)
    local strokeFn
    local function strokeRefresh(t)
        ir.strength = 0
        ir.g.Transparency = seqFor(0)
        tw(st, { Transparency = 0 }, t)
        return body.Parent ~= nil
    end
    strokeFn = strokeRefresh
    if flat then strokeFn = function() end else hook(strokeRefresh, body) end

    local lab = new("TextLabel", { BackgroundTransparency = 1, Text = SIMPLE[spec.key or ""] or SIMPLE[spec.l] or spec.l, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.55, 0, 1, 0), ZIndex = 2, TextTruncate = Enum.TextTruncate.AtEnd }, body)
    setFont(lab, Enum.FontWeight.Medium); reg(lab, "TextColor3", "text")
    -- search results: many rows share a name ("Key", "Second Key" of every feature), so the tab they come from is written next to it
    if query ~= "" and spec.t ~= "label" and spec.page and PAGES[spec.page] then
        local tb = PAGES[spec.page].tabs[spec.tab]
        if tb then
            lab.RichText = true
            lab.Text = lab.Text .. '  <font size="9" color="' .. hexOf(THEMES[mode].sub) .. '">' .. tb.name .. '</font>'
        end
    end
    if spec.t == "label" then
        -- card: [ picture ] name. The picture is spec.img (an asset id / url); without one the first letter sits on a soft tile.
        local H = spec.h or 28
        if spec.spacer then lab.Visible = false
        elseif spec.header then
            -- section divider: small caption + a thin line to the right edge (the right column passes an empty caption: line only)
            lab.Visible = false
            local capW = spec.l ~= "" and (textW(spec.l, 10) + 10) or 0
            local cap = new("TextLabel", { BackgroundTransparency = 1, Text = spec.l, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
                Position = UDim2.fromOffset(4, 0), Size = spec.capTop and UDim2.new(0, capW, 0, 24) or UDim2.new(0, capW, 1, 0), ZIndex = 2 }, body)
            -- small text on a transparent row washes out on the light glass: bold, and a darker tone in the light theme
            setFont(cap, Enum.FontWeight.Bold)
            local function capCol()
                if mode == "light" then return spec.featured and C(118, 70, 222) or C(74, 76, 84) end
                return THEMES[mode][spec.featured and "purple" or "sub"]
            end
            cap.TextColor3 = capCol(); reg(cap, "TextColor3", capCol)
            -- ONE thin line (same look as the menu's own divider) from the caption to the right edge of the right column.
            -- It lives in the slot (the card body clips), so it can reach over into the other column; the right column's header is empty.
            if spec.span and not spec.featured then   -- the top (OWNERS) header sits right under the menu's own divider: no second line there
                local line = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), ZIndex = 2 }, slot)
                -- exactly the menu's own divider (HLine): same colour token, same transparency, same fade at both ends
                reg(line, "BackgroundColor3", "divider"); reg(line, "BackgroundTransparency", "dividerT")
                line.BackgroundTransparency = clamp(THEMES[mode].dividerT + 0.06, 0, 1)
                hook(function() line.BackgroundTransparency = clamp(THEMES[mode].dividerT + 0.06, 0, 1); return line.Parent ~= nil end)
                new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.18, 0.35),
                    NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.82, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, line)
                local function fit()
                    local lx, rx = ColL.Position.X.Offset, ColR.Position.X.Offset
                    local total = (rx > lx) and (rx + ColR.Size.X.Offset - lx) or ColL.Size.X.Offset
                    line.Position = spec.capTop and UDim2.fromOffset(4 + capW, 12) or UDim2.new(0, 4 + capW, 0.5, 0)   -- capTop: tall header, caption + line at its top
                    line.Size = UDim2.fromOffset(math.max(total - 8 - capW, 10), 1)
                end
                fit()
                track(ColR:GetPropertyChangedSignal("Position"):Connect(fit))
                track(ColL:GetPropertyChangedSignal("Size"):Connect(fit))
            end
        elseif spec.comment then
            -- comment of a main contributor: "@name  ·  date" on top, the text below (wraps, up to 2 lines)
            lab.Visible = false
            local by = new("TextLabel", { BackgroundTransparency = 1, Text = "@" .. spec.by .. (spec.when and ("  ·  " .. spec.when) or ""), TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 13), ZIndex = 2, TextTruncate = Enum.TextTruncate.AtEnd }, body)
            setFont(by, Enum.FontWeight.SemiBold); reg(by, "TextColor3", "purple")
            local tx = new("TextLabel", { BackgroundTransparency = 1, Text = spec.l, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(12, 21), Size = UDim2.new(1, -24, 1, -25), ZIndex = 2, ClipsDescendants = true }, body)
            setFont(tx, Enum.FontWeight.Medium); reg(tx, "TextColor3", "text")
        else
        local sz = spec.roblox and 50 or (H - 14)
        lab.Position, lab.Size = UDim2.fromOffset(12 + sz + 10, 0), UDim2.new(1, -(12 + sz + 10 + (spec.featured and 62 or 10)), 1, 0)
        lab.TextSize = spec.featured and 14 or 12
        if spec.featured then
            -- highlighted card: accent tint + accent outline + a MAIN tag (purple, the menu's accent colour)
            -- (no tinted fill / coloured outline: the card keeps the menu's regular row look, only the MAIN pill sets it apart)
            -- (the OWNER pill was replaced by a small crown on the avatar's corner, see below)
        end
        local tile = new("Frame", { Position = UDim2.new(0, 10, 0.5, -sz / 2), Size = UDim2.fromOffset(sz, sz), ZIndex = 2, BackgroundTransparency = 1 }, body)
        if spec.featured then
            -- owner mark: a crown sitting on the top-left corner of the avatar (follows the tile when it moves)
            local crown = new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(22, 22),
                ScaleType = Enum.ScaleType.Fit, Rotation = -16, ZIndex = 8 }, body)   -- assets/contrib/owner_crown.png
            CONTRIB.get("owner_crown", function(src) if crown.Parent then crown.Image = src end end)
            -- the crown picture is a pale lilac: fine on the dark glass, too faint on the light one -> tinted purple there
            local function crownCol() return mode == "light" and C(150, 100, 245) or Color3.new(1, 1, 1) end
            crown.ImageColor3 = crownCol(); reg(crown, "ImageColor3", crownCol)
            local function put() crown.Position = UDim2.new(tile.Position.X.Scale, tile.Position.X.Offset + 5, tile.Position.Y.Scale, tile.Position.Y.Offset + 3) end
            put(); track(tile:GetPropertyChangedSignal("Position"):Connect(put))
        end
        local function picture(src)
            for _, c in ipairs(tile:GetChildren()) do if c:IsA("TextLabel") or c:IsA("ImageLabel") then c:Destroy() end end   -- placeholder letter / old picture
            local im = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = src, ScaleType = Enum.ScaleType.Fit, ZIndex = 4 }, tile)
            corner(im, spec.roblox and 12 or 8)
        end
        if spec.roblox then
            -- a Roblox account: the card shows the account's display name + @username and its CURRENT avatar headshot, re-checked every
            -- 45 s while the menu is alive (a new avatar / name shows up by itself)
            local first = spec.roblox:sub(1, 1):upper()
            local g = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = first, TextSize = 18, ZIndex = 3 }, tile)
            setFont(g, Enum.FontWeight.Bold); reg(g, "TextColor3", "text")
            local hasDesc = spec.desc and spec.desc ~= ""
            local tx0 = 12 + sz + 10
            if hasDesc then
                tile.Position = UDim2.fromOffset(10, 10)   -- picture top-left, text column to its right
                lab.Position = UDim2.fromOffset(tx0, 9); lab.Size = UDim2.new(1, -(tx0 + 62), 0, 20)
            else
                lab.Position = UDim2.new(0, tx0, 0.5, -19); lab.Size = UDim2.new(1, -(12 + sz + 72), 0, 20)
            end
            local sub = new("TextLabel", { BackgroundTransparency = 1, Text = "@" .. spec.roblox, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
                Position = hasDesc and UDim2.fromOffset(tx0, 28) or UDim2.new(0, tx0, 0.5, 2), Size = UDim2.new(1, -(12 + sz + 72), 0, 16), ZIndex = 2, TextTruncate = Enum.TextTruncate.AtEnd }, body)
            setFont(sub, Enum.FontWeight.Medium); reg(sub, "TextColor3", "sub")
            if hasDesc then
                local dsc = new("TextLabel", { BackgroundTransparency = 1, Text = spec.desc, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                    TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(tx0, 48), Size = UDim2.new(1, -(tx0 + 12), 1, -54), ZIndex = 2, ClipsDescendants = true }, body)
                setFont(dsc, Enum.FontWeight.Medium); reg(dsc, "TextColor3", "text")
            end
            task.spawn(function()
                local Players_ = game:GetService("Players")
                local uid = CONTRIB.uid(spec.roblox)
                if not uid then return end
                local lastUrl, n = nil, 0
                local req = (syn and syn.request) or request or http_request
                local acc = CONTRIB.acc[spec.roblox]
                if acc then   -- reopened tab: show what we already know at once, ask the web again only when it is stale
                    lastUrl = acc.url
                    if tile.Parent then picture(acc.src); lab.Text = acc.dn; sub.Text = acc.un end
                    for _ = 1, math.max(1, math.ceil(45 - (os.clock() - acc.t))) do if not tile.Parent then return end task.wait(1) end
                end
                while tile.Parent do
                    -- names: display name + username (UserService answers from the client, no web request needed)
                    pcall(function()
                        local info = game:GetService("UserService"):GetUserInfosByUserIdsAsync({ uid })[1]
                        if info then
                            lab.Text = (info.DisplayName and info.DisplayName ~= "") and info.DisplayName or info.Username
                            sub.Text = "@" .. info.Username
                        end
                    end)
                    -- headshot: the thumbnail API gives a url that changes when the avatar changes; the bytes are saved under a new file name
                    pcall(function()
                        if not (writefile and getcustomasset) then error("no fs") end
                        local raw
                        local u = "https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=" .. uid .. "&size=150x150&format=Png&isCircular=false"
                        if req then local r = req({ Url = u, Method = "GET" }); raw = r and r.Body else raw = game:HttpGet(u) end
                        local data = game:GetService("HttpService"):JSONDecode(raw).data[1]
                        if data and data.state == "Completed" and data.imageUrl and data.imageUrl ~= lastUrl then
                            local bytes
                            if req then local r = req({ Url = data.imageUrl, Method = "GET" }); bytes = r and r.Body else bytes = game:HttpGet(data.imageUrl) end
                            if bytes and bytes:sub(2, 4) == "PNG" then
                                pcall(function() if not isfolder("EXORA") then makefolder("EXORA") end; if not isfolder("EXORA/assets") then makefolder("EXORA/assets") end end)
                                n = n + 1
                                local path = "EXORA/assets/acc_" .. uid .. "_" .. os.time() .. "_" .. n .. ".png"
                                writefile(path, bytes)
                                lastUrl = data.imageUrl
                                local asset = getcustomasset(path)
                                CONTRIB.acc[spec.roblox] = { url = lastUrl, src = asset, dn = lab.Text, un = sub.Text, t = os.clock() }
                                if tile.Parent then picture(asset) end
                            end
                        end
                    end)
                    if not lastUrl and tile.Parent and not tile:FindFirstChildOfClass("ImageLabel") then
                        pcall(function() picture("rbxthumb://type=AvatarHeadShot&id=" .. uid .. "&w=150&h=150") end)   -- fallback without file access
                    end
                    for _ = 1, (lastUrl and 45 or 6) do if not tile.Parent then return end task.wait(1) end   -- no picture yet: retry soon
                end
            end)
            if spec.body then
                -- the owner's full-body avatar picture straight from Roblox (current skin; re-checked every 45 s), standing on the card's top edge
                -- with a soft glow behind, a shadow under the feet and a gentle idle sway
                local BW = 124
                if A.glow then
                    new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.62, 0, 0, -48), Size = UDim2.fromOffset(170, 130),
                        BackgroundTransparency = 1, Image = A.glow, ImageColor3 = Color3.fromRGB(205, 190, 255), ImageTransparency = 0.7, ZIndex = 19 }, slot)
                end
                if A.shadow then
                    new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.62, 0, 0, 4), Size = UDim2.fromOffset(86, 18),
                        BackgroundTransparency = 1, Image = A.shadow, ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.4, ZIndex = 19 }, slot)
                end
                local bodyImg = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.62, 0, 0, 12), Size = UDim2.fromOffset(BW, BW),
                    BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 20, Visible = false }, slot)
                task.spawn(function()   -- idle sway
                    local t0 = os.clock()
                    while bodyImg.Parent do
                        local t = os.clock() - t0
                        bodyImg.Position = UDim2.new(0.62, 0, 0, 12 + math.sin(t * 2.2 + (spec.roblox:byte(1) % 7)) * 1.6)
                        bodyImg.Rotation = math.sin(t * 1.4 + (spec.roblox:byte(1) % 5)) * 1.3
                        task.wait(1 / 30)
                    end
                end)
                task.spawn(function()
                    local uid = CONTRIB.uid(spec.roblox)
                    if not uid then return end
                    local req = (syn and syn.request) or request or http_request
                    local lastUrl, n = nil, 0
                    while bodyImg.Parent do
                        pcall(function()
                            if not (writefile and getcustomasset) then error("no fs") end
                            local u = "https://thumbnails.roblox.com/v1/users/avatar?userIds=" .. uid .. "&size=420x420&format=Png&isCircular=false"
                            local raw
                            if req then local r = req({ Url = u, Method = "GET" }); raw = r and r.Body else raw = game:HttpGet(u) end
                            local data = HttpService:JSONDecode(raw).data[1]
                            if data and data.state == "Completed" and data.imageUrl and data.imageUrl ~= lastUrl then
                                local bytes
                                if req then local r = req({ Url = data.imageUrl, Method = "GET" }); bytes = r and r.Body else bytes = game:HttpGet(data.imageUrl) end
                                if bytes and bytes:sub(2, 4) == "PNG" then
                                    pcall(function() if not isfolder("EXORA") then makefolder("EXORA") end; if not isfolder("EXORA/assets") then makefolder("EXORA/assets") end end)
                                    n = n + 1
                                    local path = "EXORA/assets/body_" .. uid .. "_" .. os.time() .. "_" .. n .. ".png"
                                    writefile(path, bytes)
                                    lastUrl = data.imageUrl
                                    bodyImg.Image = getcustomasset(path); bodyImg.Visible = true
                                end
                            end
                        end)
                        if not lastUrl and not bodyImg.Visible then   -- fallback without file access
                            pcall(function() bodyImg.Image = "rbxthumb://type=Avatar&id=" .. uid .. "&w=420&h=420"; bodyImg.Visible = true end)
                        end
                        for _ = 1, (lastUrl and 45 or 6) do if not bodyImg.Parent then return end task.wait(1) end
                    end
                end)
            end
            if spec.sit then
                -- The owner's character (built from the account's CURRENT avatar) sits on the card's top edge and plays a looping animation.
                -- A ViewportFrame has no physics / animation step, so every frame the joints are solved by hand and the animation's
                -- keyframes (spec.sitAnim = base pose of the whole body, spec.sitOver = optional animation that only moves the right arm,
                -- e.g. a wave) are read with KeyframeSequenceProvider and blended here.
                local RunService_ = game:GetService("RunService")
                local VW, VH, FOV, DIST = 180, 210, 30, 18
                local vf = new("ViewportFrame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.84, 0, 0, (CONTRIB.seatY or 3) + (spec.drop or 0)),
                    Size = UDim2.fromOffset(VW, VH), BackgroundTransparency = 1, ZIndex = 20, Ambient = Color3.fromRGB(235, 235, 240),
                    LightColor = Color3.fromRGB(255, 255, 255), LightDirection = Vector3.new(-0.4, -0.8, -0.6) }, slot)
                local cam = Instance.new("Camera"); cam.FieldOfView = FOV
                cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, -DIST), Vector3.new(0, 0, 0)); cam.Parent = vf; vf.CurrentCamera = cam
                -- a soft light behind the character (dark outfits stay readable on the dark card) and a soft shadow on the card edge under it
                local glowImg, shadowImg
                if A.glow then
                    glowImg = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.84, 0, 0, -28), Size = UDim2.fromOffset(150, 120),
                        BackgroundTransparency = 1, Image = A.glow, ImageColor3 = Color3.fromRGB(205, 190, 255), ImageTransparency = 0.72, ZIndex = 19 }, slot)
                end
                if A.shadow then
                    shadowImg = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.84, 0, 0, 6), Size = UDim2.fromOffset(92, 20),
                        BackgroundTransparency = 1, Image = A.shadow, ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.45, ZIndex = 19 }, slot)
                end
                -- the character can be taken out with the mouse (it becomes a free pal, see Screen Pals) and put back by dropping it on this card
                CONTRIB.slots = CONTRIB.slots or {}; CONTRIB.slots[spec.roblox] = slot
                local grab = new("TextButton", { Text = "", BackgroundTransparency = 1, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0.84, 0, 0, -34), Size = UDim2.fromOffset(78, 100), ZIndex = 30 }, slot)
                grab.InputBegan:Connect(function(inp)
                    if inp.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
                    local start0 = UIS:GetMouseLocation()
                    local c
                    c = RunService_.Heartbeat:Connect(function()
                        if not grab.Parent or not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then c:Disconnect(); return end
                        if (UIS:GetMouseLocation() - start0).Magnitude > 8 then
                            c:Disconnect()
                            if ENV.EXORA_PALS_GRAB then ENV.EXORA_PALS_GRAB(spec.roblox) end
                        end
                    end)
                end)

                local KSP = game:GetService("KeyframeSequenceProvider")
                local function sampler(id)   -- -> { len, pose = function(part, t) -> CFrame | nil }
                    if CONTRIB.kfs and CONTRIB.kfs[id] then return CONTRIB.kfs[id] end
                    local ok, ks = pcall(function() return KSP:GetKeyframeSequenceAsync("rbxassetid://" .. id) end)
                    if not ok or not ks then return nil end
                    local kfs = {}
                    for _, k in ipairs(ks:GetKeyframes()) do
                        local map = {}
                        local function collect(p) map[p.Name] = p.CFrame; for _, c in ipairs(p:GetChildren()) do if c:IsA("Pose") then collect(c) end end end
                        for _, p in ipairs(k:GetChildren()) do if p:IsA("Pose") then collect(p) end end
                        kfs[#kfs + 1] = { t = k.Time, map = map }
                    end
                    table.sort(kfs, function(a, b) return a.t < b.t end)
                    local len = kfs[#kfs] and kfs[#kfs].t or 0
                    if #kfs == 0 then return nil end
                    local S = { len = len }
                    function S.pose(part, t)
                        if len <= 0 then return kfs[1].map[part] end
                        t = t % len
                        local a, b = kfs[1], kfs[#kfs]
                        for i = 1, #kfs do if kfs[i].t <= t then a = kfs[i]; b = kfs[i + 1] or kfs[1] end end
                        local ca, cb = a.map[part], b.map[part]
                        if not ca then return nil end
                        if not cb then return ca end
                        local span = (b.t > a.t) and (b.t - a.t) or (len - a.t + b.t)
                        return ca:Lerp(cb, span > 0 and math.clamp((t - a.t) / span, 0, 1) or 0)
                    end
                    CONTRIB.kfs = CONTRIB.kfs or {}
                    CONTRIB.kfs[id] = S
                    return S
                end

                local model, conn
                CONTRIB.seq = (CONTRIB.seq or 0) + 1
                local ownId = CONTRIB.seq   -- marks the character this card is animating
                local function clearChar()
                    if conn then conn:Disconnect(); conn = nil end
                    -- the character may have been parked for the next visit (renderContent) or already be sitting on a newer card:
                    -- it is only ours to destroy while it still carries our mark
                    if model then
                        if model:GetAttribute("own") == ownId then model:Destroy() end
                        model = nil
                    end
                end
                local ARM ={ RightUpperArm = true, RightLowerArm = true, RightHand = true, LeftUpperArm = true, LeftLowerArm = true, LeftHand = true }
                local function buildChar(uid, fresh)
                    vf:SetAttribute("uid", uid)
                    local ok, m = pcall(function()
                        local parked = CONTRIB.parked and CONTRIB.parked[uid]
                        if parked and not fresh then CONTRIB.parked[uid] = nil; return parked end   -- the very character from the last visit
                        local c = CONTRIB.tpl[uid]
                        if c and not fresh then return c.m:Clone() end   -- reuse the avatar fetched at start-up / on an earlier visit
                        local mm = Players:CreateHumanoidModelFromUserId(uid)
                        CONTRIB.tpl[uid] = { m = mm:Clone(), t = os.clock() }
                        return mm
                    end)
                    if not ok or not m or not vf.Parent then return end
                    clearChar()
                    model = m
                    m:SetAttribute("own", ownId)
                    for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
                    local rootPart = m:FindFirstChild("HumanoidRootPart")
                    m.Parent = vf
                    pcall(function() game:GetService("ContentProvider"):PreloadAsync(m:GetDescendants()) end)

                    -- joints: Motor6D / Weld (Part0, Part1, C0, C1) and the newer AnimationConstraint (Attachment0 / Attachment1), root first
                    local joints, order, done = {}, {}, { [rootPart] = true }
                    for _, d in ipairs(m:GetDescendants()) do
                        local j
                        if (d:IsA("Motor6D") or d:IsA("Weld")) and d.Part0 and d.Part1 then
                            j = { obj = d, p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1, moves = d:IsA("Motor6D") }
                        elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
                            local a0, a1 = d.Attachment0, d.Attachment1
                            if a0.Parent and a0.Parent:IsA("BasePart") and a1.Parent and a1.Parent:IsA("BasePart") then
                                j = { obj = d, p0 = a0.Parent, p1 = a1.Parent, c0 = a0.CFrame, c1 = a1.CFrame, moves = true }
                            end
                        end
                        if j then joints[#joints + 1] = j end
                    end
                    -- joints are walked from the root outwards; an accessory weld may be written the other way round (Part0 = the handle),
                    -- then it is solved backwards (rev) so hats and hair still end up on the head
                    local progress = true
                    while progress do
                        progress = false
                        for _, j in ipairs(joints) do
                            if done[j.p0] and not done[j.p1] then done[j.p1] = true; order[#order + 1] = j; progress = true
                            elseif done[j.p1] and not done[j.p0] then done[j.p0] = true; j.rev = true; order[#order + 1] = j; progress = true end
                        end
                    end

                    -- the head mesh does not draw inside a ViewportFrame: the real head is hidden (hair / hats stay attached to it) and a plain
                    -- head in the avatar's skin colour with the default face follows it
                    local realHead = m:FindFirstChild("Head")
                    local stand
                    -- (off: these avatars are HEADLESS - the real head is meant to be invisible, so nothing is added; set CONTRIB.fakeHead for a stand-in)
                    if realHead and CONTRIB.fakeHead then
                        local bc = m:FindFirstChildOfClass("BodyColors")
                        stand = Instance.new("Part")
                        stand.Name = "ViewHead"; stand.Anchored = true; stand.CanCollide = false; stand.Size = Vector3.new(1.2, 1.2, 1.2)
                        stand.Color = bc and bc.HeadColor3 or realHead.Color; stand.Material = Enum.Material.SmoothPlastic
                        local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Head; sm.Scale = Vector3.new(1.25, 1.25, 1.25); sm.Parent = stand
                        local face = Instance.new("Decal"); face.Texture = "rbxasset://textures/face.png"; face.Face = Enum.NormalId.Front; face.Parent = stand
                        -- the account's own face and head colour (from its avatar description), when they can be read
                        pcall(function()
                            local desc = Players:GetHumanoidDescriptionFromUserId(uid)
                            if desc.HeadColor then stand.Color = desc.HeadColor end
                            if desc.Face and desc.Face ~= 0 then
                                local asset = game:GetService("InsertService"):LoadAsset(desc.Face)
                                local dc = asset:FindFirstChildWhichIsA("Decal", true)
                                if dc and dc.Texture ~= "" then face.Texture = dc.Texture end
                                asset:Destroy()
                            end
                        end)
                        realHead.Transparency = 1
                        stand.Parent = m
                    end

                    local base = spec.sitAnim and sampler(spec.sitAnim)
                    local over = type(spec.sitOver) == "number" and sampler(spec.sitOver) or nil   -- an animation id that only moves the right arm
                    local legs = spec.sitOver == "legs"                                           -- built-in: shins swinging while sitting
                    local wave = spec.sitOver == "wave"                                         -- built-in wave: raised right arm, swinging forearm
                    local rh, lh = nil, nil
                    local t0 = os.clock()
                    -- a parked character comes back already posed: the untouched root CFrame is remembered on the model, so turning and
                    -- seating it again starts from the same place every time
                    local root0 = m:GetAttribute("root0")
                    if typeof(root0) ~= "CFrame" then root0 = rootPart.CFrame; m:SetAttribute("root0", root0) end
                    local rootCF = root0 * CFrame.Angles(0, math.rad(spec.yaw or 8), 0)   -- turned to the right (spec.yaw, degrees; negative = to the left)
                    local function apply(t)
                        if base then
                            for _, j in ipairs(order) do
                                if j.moves then
                                    local nm = j.p1.Name
                                    local c = (over and ARM[nm] and over.pose(nm, t)) or base.pose(nm, t)
                                    if legs and (j.obj.Name == "RightKnee" or j.obj.Name == "LeftKnee") then
                                        -- dangling legs: the shins swing alternately around the sitting pose
                                        local ph = j.obj.Name == "RightKnee" and 0 or math.pi
                                        c = (c or CFrame.new()) * CFrame.Angles(math.rad(-26 + 26 * math.sin(t * 3.4 + ph)), 0, 0)
                                    elseif wave and j.obj.Name == "RightShoulder" then
                                        c = CFrame.Angles(math.rad(-25), 0, math.rad(128 + 6 * math.sin(t * 7)))
                                    elseif wave and j.obj.Name == "RightElbow" then
                                        c = CFrame.Angles(math.rad(-20), 0, math.rad(24 * math.sin(t * 7)))
                                    elseif wave and j.obj.Name == "RightWrist" then
                                        c = CFrame.Angles(0, 0, math.rad(14 * math.sin(t * 7 + 1)))
                                    end
                                    if c then j.obj.Transform = c end
                                end
                            end
                        else   -- no animation: built-in sitting pose, thighs forward and shins swinging
                            for _, j in ipairs(order) do
                                local n = j.obj.Name
                                if n == "RightHip" or n == "LeftHip" then j.obj.Transform = CFrame.Angles(math.rad(90), 0, 0)
                                elseif n == "RightKnee" then j.obj.Transform = CFrame.Angles(math.rad(-80 + 28 * math.sin(t * 3.2)), 0, 0)
                                elseif n == "LeftKnee" then j.obj.Transform = CFrame.Angles(math.rad(-80 + 28 * math.sin(t * 3.2 + math.pi)), 0, 0) end
                            end
                        end
                    end
                    -- the account's real head: its headshot picture (hair, hats and face as they look) on a flat card that always faces the camera.
                    -- It replaces the plain head once the picture is known; head accessories are hidden then (they are part of the picture).
                    local shotPart, shotDecal, shotSrc
                    do
                        shotPart = m:FindFirstChild("ViewHeadShot")   -- already there on a parked character
                        if shotPart then shotDecal = shotPart:FindFirstChildOfClass("Decal") end
                        if not (shotPart and shotDecal) then
                            shotPart = Instance.new("Part")
                            shotPart.Name = "ViewHeadShot"; shotPart.Anchored = true; shotPart.CanCollide = false; shotPart.Transparency = 1
                            shotPart.Size = Vector3.new(2.3, 2.3, 0.05)
                            shotDecal = Instance.new("Decal"); shotDecal.Face = Enum.NormalId.Front; shotDecal.Parent = shotPart
                            shotPart.Parent = m
                        end
                    end
                    local headAcc = {}
                    for _, d in ipairs(m:GetChildren()) do
                        if d:IsA("Accessory") and d:FindFirstChild("Handle") then
                            local at = d.Handle:FindFirstChildWhichIsA("Attachment")
                            local n = at and at.Name or ""
                            if n:find("Hat") or n:find("Hair") or n:find("Face") then headAcc[#headAcc + 1] = d.Handle end
                        end
                    end
                    local function solve()
                        rootPart.CFrame = rootCF
                        for _, j in ipairs(order) do
                            local tr = j.moves and j.obj.Transform or CFrame.new()
                            if j.rev then j.p0.CFrame = j.p1.CFrame * j.c1 * tr:Inverse() * j.c0:Inverse()
                            else j.p1.CFrame = j.p0.CFrame * j.c0 * tr * j.c1:Inverse() end
                        end
                        if stand then stand.CFrame = realHead.CFrame end
                        local acc = CONTRIB.acc[spec.roblox]
                        if CONTRIB.useShot and acc and acc.src and acc.src ~= shotSrc then   -- useShot: tried, looked worse than the plain head -> off
                            shotSrc = acc.src; shotDecal.Texture = acc.src
                            if stand then stand.Transparency = 1; for _, c in ipairs(stand:GetChildren()) do if c:IsA("Decal") then c.Transparency = 1 end end end
                            for _, h in ipairs(headAcc) do h.Transparency = 1 end
                        end
                        if shotSrc then
                            local pos = realHead.Position + Vector3.new(0, -0.05, 0)
                            shotPart.CFrame = CFrame.lookAt(pos, cam.CFrame.Position)
                        end
                    end
                    -- seat height: put the bottom of the pelvis on world y = 0 (that is where the card's edge is drawn)
                    apply(0); solve()
                    local lt = m:FindFirstChild("LowerTorso")
                    if lt then rootCF = CFrame.new(0, -(lt.Position.Y - 0.75), 0) * rootCF end   -- 0.75: pelvis centre to the underside of the thighs
                    local sinceStep = 0
                    conn = RunService_.Heartbeat:Connect(function(dt)
                        if not vf.Parent or vf:GetAttribute("gone") then return end   -- "gone": the card is leaving (tab switched), stay hidden
                        local away = CONTRIB.away and CONTRIB.away[spec.roblox] and true or false   -- taken out: the seat stays empty
                        if vf.Visible == away then
                            vf.Visible = not away; grab.Visible = not away
                            if glowImg then glowImg.Visible = not away end
                            if shadowImg then shadowImg.Visible = not away end
                        end
                        if away or not visible then return end   -- seat empty / menu hidden: nothing to animate
                        sinceStep = sinceStep + dt
                        if sinceStep < 1 / 30 then return end    -- the sitting pose is solved at 30 Hz, not every frame
                        sinceStep = 0
                        apply(os.clock() - t0); solve()
                    end)
                end
                task.spawn(function()
                    local uid = CONTRIB.uid(spec.roblox)
                    if not uid then return end
                    buildChar(uid)
                    -- A new skin: fetching and building the avatar again costs a long frame, so it is only done when the account's
                    -- headshot url has changed (the card's picture loop checks it every 45 s) - or every 10 minutes when that is unknown.
                    local function shotUrl() local a = CONTRIB.acc[spec.roblox]; return a and a.url or nil end
                    local seen, age = shotUrl(), 0
                    while vf.Parent do
                        for _ = 1, 5 do if not vf.Parent then break end task.wait(1) end
                        age = age + 5
                        local now = shotUrl()
                        if seen == nil then seen = now end
                        if vf.Parent and not vf:GetAttribute("gone") and ((now ~= nil and now ~= seen) or (now == nil and age >= 600)) then
                            seen, age = now, 0
                            buildChar(uid, true)
                        end
                    end
                    clearChar()
                end)
            end
        elseif spec.img then
            picture(spec.img)
        else
            local first = spec.l:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
            local g = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = first:upper(), TextSize = 16, ZIndex = 3 }, tile)
            setFont(g, Enum.FontWeight.Bold); reg(g, "TextColor3", "text")
            -- the picture is fetched (once, then cached on disk) while the letter is shown; it replaces the letter when it arrives
            if spec.slug then
                CONTRIB.get(spec.slug, function(src) if tile.Parent then picture(src) end end)   -- queued, cached for the session
            end
        end
        end   -- card (not header / spacer)
    end

    if spec.t == "toggle" then

        local track_ = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(24, 12), ZIndex = 2 }, body)
        corner(track_)
        local ts = new("UIStroke", { Thickness = 1 }, track_)
        local halo = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundTransparency = 1, ZIndex = 2 }, track_)
        corner(halo)
        local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 8), ZIndex = 3 }, track_)
        corner(knob)
        local kglow = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 1 }, knob)
        local function refresh(t)
            local th, on = THEMES[mode], Values[spec.key]
            local pos = on and UDim2.new(1, -6, 0.5, 0) or UDim2.new(0, 6, 0.5, 0)
            tw(track_, { BackgroundColor3 = on and th.trackOn or th.trackOff, BackgroundTransparency = on and th.trackOnT or th.trackOffT }, t)
            tw(knob, { Position = pos, BackgroundColor3 = on and th.knobOn or th.knob }, t, Enum.EasingStyle.Back)
            kglow.Color = th.knobOn
            tw(kglow, { Transparency = on and 0.35 or 1 }, t)
            tw(ts, { Color = on and th.purple or th.ctrlStroke, Transparency = on and 0.8 or 0.92 }, t)
            halo.BackgroundColor3 = Color3.new(1, 1, 1)
            tw(halo, { Position = pos - UDim2.fromOffset(3, 0), BackgroundTransparency = on and 0.9 or 1 }, t)
            return body.Parent ~= nil
        end
        refresh(0); hook(refresh, track_)
        local hit = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, body)
        track(hit.MouseButton1Click:Connect(function()
            Values[spec.key] = not Values[spec.key]
            refresh(0.22); strokeFn(0.25); fire(spec)
            if syncDeps then syncDeps() end
        end))

    elseif spec.t == "slider" then
        local frac = clamp((Values[spec.key] - spec.min) / (spec.max - spec.min), 0, 1)
        local tr = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.46, 0, 0.5, 0), Size = UDim2.new(0.54, -64, 0, 3), ZIndex = 2 }, body)
        corner(tr); reg(tr, "BackgroundColor3", "sliderTrack")
        local fill = new("Frame", { Size = UDim2.fromScale(frac, 1), ZIndex = 3 }, tr); corner(fill); reg(fill, "BackgroundColor3", "sliderFill")
        local thumb = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(frac, 0.5), Size = UDim2.fromOffset(9, 9), ZIndex = 4 }, tr)
        corner(thumb); reg(thumb, "BackgroundColor3", "sliderFill"); thumb.Size = UDim2.fromOffset(10, 10)
        local tglow = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.4 }, thumb)
        reg(tglow, "Color", "sliderFill")
        local val = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -11, 0.5, 0),
            Size = UDim2.fromOffset(50, 16), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2 }, body)
        setFont(val); reg(val, "TextColor3", "sub")
        local function show() val.Text = tostring(round(Values[spec.key])) .. spec.sfx end
        show()
        local function setX(x)
            local f = clamp((x - tr.AbsolutePosition.X) / math.max(tr.AbsoluteSize.X, 1), 0, 1)
            local v = round(spec.min + f * (spec.max - spec.min))
            Values[spec.key] = v
            local ff = (v - spec.min) / (spec.max - spec.min)
            tw(fill, { Size = UDim2.fromScale(ff, 1) }, 0.06); tw(thumb, { Position = UDim2.fromScale(ff, 0.5) }, 0.06)
            show()
        end
        local hit = new("TextButton", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.46, -6, 0.5, 0),
            Size = UDim2.new(0.54, -52, 0, 24), ZIndex = 6 }, body)
        track(hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then
                sliderDrag = { move = setX, spec = spec }
                tw(thumb, { Size = UDim2.fromOffset(13, 13) }, 0.12)
                sliderDrag.done = function() tw(thumb, { Size = UDim2.fromOffset(10, 10) }, 0.15) end
                setX(mousePos().X)
            end
        end))

        track(hit.MouseEnter:Connect(function() if not sliderDrag then tw(thumb, { Size = UDim2.fromOffset(12, 12) }, 0.18, Enum.EasingStyle.Back) end end))
        track(hit.MouseLeave:Connect(function() if not sliderDrag then tw(thumb, { Size = UDim2.fromOffset(10, 10) }, 0.18) end end))

    elseif spec.t == "drop" then
        local btn = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(104, 20), ZIndex = 2 }, body)
        corner(btn, 7); reg(btn, "BackgroundColor3", "ctrl"); reg(btn, "BackgroundTransparency", "ctrlT")
        local bs = new("UIStroke", { Thickness = 1 }, btn); reg(bs, "Color", "ctrlStroke"); reg(bs, "Transparency", "ctrlStrokeT")
        local t = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -28, 1, 0), Text = tostring(Values[spec.key]),
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, btn)
        setFont(t); reg(t, "TextColor3", "text")
        local chev = icon(btn, "chevron", 10, "sub")
        chev.Position = UDim2.new(1, -12, 0.5, 0)
        popFx(btn, 1.03)
        track(btn.MouseButton1Click:Connect(function()
            if popup and popupBtn == btn then closePopup() return end

            tw(chev, { Rotation = 180 }, 0.25, Enum.EasingStyle.Back)
            if spec.refresh then spec.refresh() end
            openDrop(btn, spec, function(opt)
                Values[spec.key] = opt; t.Text = opt; fire(spec)
                if syncDeps then syncDeps() end

                t.Position = UDim2.fromOffset(9, 6); t.TextTransparency = 1
                tw(t, { Position = UDim2.fromOffset(9, 0), TextTransparency = 0 }, 0.25)
            end)
            task.spawn(function()
                while popup and popupBtn == btn do task.wait(0.05) end
                tw(chev, { Rotation = 0 }, 0.25, Enum.EasingStyle.Back)
            end)
        end))

    elseif spec.t == "players" then
        -- player list: avatar, name and a status chip (friendly / neutral / enemy). Click the chip to change it: friendly > enemy > neutral.
        lab.Size = UDim2.new(0.4, 0, 0, 26)
        local PlayersSvc = game:GetService("Players")
        local box = new("TextBox", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(130, 18), ZIndex = 3,
            Text = "", PlaceholderText = "Search players", TextSize = 10, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left }, body)
        corner(box, 6); reg(box, "BackgroundColor3", "ctrl"); reg(box, "BackgroundTransparency", "ctrlT"); setFont(box)
        reg(box, "TextColor3", "text"); reg(box, "PlaceholderColor3", "sub")
        new("UIPadding", { PaddingLeft = UDim.new(0, 7) }, box)
        local list = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 28), Size = UDim2.new(1, -12, 1, -34),
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, ZIndex = 3 }, body)
        new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, list)
        local COLS = { friendly = Color3.fromRGB(86, 222, 134), neutral = Color3.fromRGB(190, 190, 208), enemy = Color3.fromRGB(255, 92, 100) }
        local COLS_L = { friendly = Color3.fromRGB(22, 140, 72), neutral = Color3.fromRGB(88, 90, 104), enemy = Color3.fromRGB(208, 44, 56) }
        local NEXT = { neutral = "friendly", friendly = "enemy", enemy = "neutral" }
        local items, paints = {}, {}
        local empty = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Text = "No other players here", TextSize = 11, ZIndex = 4, Visible = false }, list)
        setFont(empty); reg(empty, "TextColor3", "sub")
        local function repaint() for _, f in ipairs(paints) do f() end end
        local function refresh()
            for _, it in ipairs(items) do pcall(it.Destroy, it) end
            items, paints = {}, {}
            local q = box.Text:lower()
            local plist = PlayersSvc:GetPlayers()
            table.sort(plist, function(a, b) return a.Name:lower() < b.Name:lower() end)
            local n = 0
            for _, p in ipairs(plist) do
                if p ~= PlayersSvc.LocalPlayer and (q == "" or p.Name:lower():find(q, 1, true) or p.DisplayName:lower():find(q, 1, true)) then
                    n = n + 1
                    local r = new("Frame", { Size = UDim2.new(1, -4, 0, 26), LayoutOrder = n, ZIndex = 4 }, list)
                    corner(r, 7); reg(r, "BackgroundColor3", "ctrl"); reg(r, "BackgroundTransparency", "ctrlT")
                    local av = new("ImageLabel", { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromRGB(40, 44, 60), ZIndex = 5 }, r)
                    corner(av)
                    task.spawn(function()
                        local ok, img = pcall(PlayersSvc.GetUserThumbnailAsync, PlayersSvc, p.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
                        if ok and av.Parent then av.Image = img end
                    end)
                    local nm = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -104, 1, 0), TextSize = 10, ZIndex = 5,
                        Text = (p.DisplayName ~= p.Name) and (p.DisplayName .. "  @" .. p.Name) or p.Name, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, r)
                    setFont(nm); reg(nm, "TextColor3", "text")
                    local chip = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(70, 18), TextSize = 10, ZIndex = 5, AutoButtonColor = false }, r)
                    corner(chip, 6); setFont(chip, Enum.FontWeight.SemiBold)
                    local cst = new("UIStroke", { Thickness = 1, Transparency = 0.7 }, chip)
                    local function paint()
                        local s, manual = STATUS.get(p)
                        chip.Text = s .. (manual and "" or " ·")   -- a dot = decided automatically (friends / teams)
                        local col = (mode == "light" and COLS_L or COLS)[s]   -- the pastel tones vanish on the light glass
                        chip.TextColor3, chip.BackgroundColor3, cst.Color = col, col, col
                        chip.BackgroundTransparency = 0.84
                    end
                    paint(); paints[#paints + 1] = paint
                    track(chip.MouseButton1Click:Connect(function()
                        STATUS.set(p, NEXT[(STATUS.get(p))] or "friendly"); paint()
                        local s = chip:FindFirstChild("PopScale") or new("UIScale", { Name = "PopScale" }, chip)
                        s.Scale = 1.14; tw(s, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
                    end))
                    items[#items + 1] = r
                end
            end
            empty.Visible = n == 0
        end
        refresh()
        track(box:GetPropertyChangedSignal("Text"):Connect(refresh))
        track(PlayersSvc.PlayerAdded:Connect(function() task.delay(0.4, function() if list.Parent then refresh() end end) end))
        track(PlayersSvc.PlayerRemoving:Connect(function() task.delay(0.1, function() if list.Parent then refresh() end end) end))
        task.spawn(function() while list.Parent do task.wait(1.5); if list.Parent then repaint() end end end)   -- auto statuses arrive a moment later

    elseif spec.t == "color" then
        -- colour row: a swatch + its hex code; click opens the picker
        Values[spec.key] = hexOf(colorFrom(Values[spec.key]))   -- old configs stored a preset name ("Cyan")
        local btn = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(88, 20), ZIndex = 2, Text = "" }, body)
        corner(btn, 7); reg(btn, "BackgroundColor3", "ctrl"); reg(btn, "BackgroundTransparency", "ctrlT")
        local bs = new("UIStroke", { Thickness = 1 }, btn); reg(bs, "Color", "ctrlStroke"); reg(bs, "Transparency", "ctrlStrokeT")
        local sw = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 5, 0.5, 0), Size = UDim2.fromOffset(16, 12), ZIndex = 3,
            BackgroundColor3 = colorFrom(Values[spec.key]) }, btn)
        corner(sw, 4); new("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.75 }, sw)
        local t = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -30, 1, 0), Text = Values[spec.key],
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, btn)
        setFont(t); reg(t, "TextColor3", "text")
        popFx(btn, 1.03)
        track(btn.MouseButton1Click:Connect(function()
            if popup and popupBtn == btn then closePopup() return end
            openPicker(btn, spec, function(c) sw.BackgroundColor3 = c; t.Text = hexOf(c) end)
        end))

    elseif spec.t == "key" then
        local btn = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(76, 21), ZIndex = 2 }, body)
        corner(btn); reg(btn, "BackgroundColor3", "ctrl"); reg(btn, "BackgroundTransparency", "ctrlT")
        local bs = new("UIStroke", { Thickness = 1 }, btn); reg(bs, "Color", "ctrlStroke"); reg(bs, "Transparency", "ctrlStrokeT")
        local t = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = tostring(Values[spec.key]), TextSize = 11, ZIndex = 3 }, btn)
        setFont(t); reg(t, "TextColor3", "sub")
        popFx(btn, 1.05)
        if spec.mode then
            -- mode chip next to the key (HOLD / TOGGLE / ALWAYS); right-click the key button to change it
            local m = spec.mode
            local mk = spec.key:gsub("[^/]+$", m.key)
            if Values[mk] == nil or not table.find(m.o, Values[mk]) then Values[mk] = m.def end
            local chip = new("TextButton", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -90, 0.5, 0),
                Size = UDim2.fromOffset(0, 15), AutomaticSize = Enum.AutomaticSize.X, TextSize = 9, ZIndex = 4, AutoButtonColor = false }, body)
            new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, chip)
            corner(chip, 7); setFont(chip, Enum.FontWeight.SemiBold)
            local cs = new("UIStroke", { Thickness = 1 }, chip)
            reg(cs, "Color", "ctrlStroke"); reg(cs, "Transparency", "ctrlStrokeT")
            reg(chip, "BackgroundColor3", "ctrl"); reg(chip, "BackgroundTransparency", "ctrlT"); reg(chip, "TextColor3", "sub")
            local function showChip(pop)
                local v = Values[mk]
                chip.Text = v:upper()
                tw(chip, { TextTransparency = v == m.def and 0.35 or 0 }, 0.2)
                if pop and AnimOn then
                    local s = chip:FindFirstChild("PopScale") or new("UIScale", { Name = "PopScale" }, chip)
                    s.Scale = 1.18; tw(s, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
                end
            end
            showChip()
            -- left-click the chip = next mode (quick cycle); right-click the key = full list with descriptions
            track(chip.MouseButton1Click:Connect(function()
                local idx = table.find(m.o, Values[mk]) or 1
                Values[mk] = m.o[idx % #m.o + 1]
                showChip(true); fire(spec)
            end))
            track(chip.MouseButton2Click:Connect(function()
                if popup and popupBtn == btn then closePopup() return end
                openDrop(btn, { key = mk, o = m.o, desc = m.desc }, function(opt) Values[mk] = opt; showChip(true); fire(spec) end)
            end))
            local mspec = { key = mk, o = m.o, desc = m.desc }
            track(btn.MouseButton2Click:Connect(function()
                if listening then listening.cancel() end
                if popup and popupBtn == btn then closePopup() return end
                openDrop(btn, mspec, function(opt) Values[mk] = opt; showChip(true); fire(spec) end)
            end))        end
        track(btn.MouseButton1Click:Connect(function()
            if listening then listening.cancel() end

            t.Text = "..."
            local pulse = AnimOn and TweenService:Create(t, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.65 })
            if pulse then pulse:Play() end
            local me
            local function stop() if pulse then pulse:Cancel() end; t.TextTransparency = 0 end
            me = {
                cancel = function() stop(); t.Text = tostring(Values[spec.key]); if listening == me then listening = nil end end,
                set = function(name)
                    stop(); Values[spec.key] = name; t.Text = name

                    local s = btn:FindFirstChild("PopScale"); if s then s.Scale = 1.12; tw(s, { Scale = 1 }, 0.3, Enum.EasingStyle.Back) end
                    if listening == me then listening = nil end
                    fire(spec)
                end,
            }
            listening = me
        end))

    elseif spec.t == "input" then
        -- text field: same control look as the dropdowns; committed on Enter / when it loses focus
        local wrap = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(132, 20), ZIndex = 2 }, body)
        corner(wrap, 7); reg(wrap, "BackgroundColor3", "ctrl"); reg(wrap, "BackgroundTransparency", "ctrlT")
        local ws = new("UIStroke", { Thickness = 1 }, wrap); reg(ws, "Color", "ctrlStroke"); reg(ws, "Transparency", "ctrlStrokeT")
        local box = new("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -18, 1, 0), ZIndex = 3,
            Text = tostring(Values[spec.key] or ""), PlaceholderText = spec.ph or "", TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false, TextTruncate = Enum.TextTruncate.AtEnd }, wrap)
        setFont(box); reg(box, "TextColor3", "text"); reg(box, "PlaceholderColor3", "sub")
        track(box.Focused:Connect(function() tw(ws, { Color = THEMES[mode].purple, Transparency = 0.15 }, 0.15) end))
        track(box.FocusLost:Connect(function()
            tw(ws, { Color = THEMES[mode].ctrlStroke, Transparency = THEMES[mode].ctrlStrokeT }, 0.2)
            if spec.onText then   -- one-shot field (import): hand the raw text over, never store it
                local raw = box.Text; box.Text = ""
                if raw ~= "" and spec.onText then task.spawn(spec.onText, raw) end
                return
            end
            local v = (box.Text:gsub("^%s+", "")); v = (v:gsub("%s+$", "")):sub(1, 28)
            box.Text = v
            Values[spec.key] = v
            fire(spec)
        end))

    elseif spec.t == "button" then
        local btn = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(76, 21), ZIndex = 2 }, body)
        corner(btn); reg(btn, "BackgroundColor3", "accent"); btn.BackgroundTransparency = 0.12
        local t = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = spec.txt, TextSize = 11, ZIndex = 3 }, btn)
        setFont(t, Enum.FontWeight.SemiBold); reg(t, "TextColor3", "accentInk")
        track(btn.MouseEnter:Connect(function() tw(btn, { BackgroundTransparency = 0 }, 0.12) end))
        track(btn.MouseLeave:Connect(function() tw(btn, { BackgroundTransparency = 0.12 }, 0.12) end))
        track(btn.MouseButton1Click:Connect(function() tw(btn, { Size = UDim2.fromOffset(70, 19) }, 0.06); task.delay(0.07, function() tw(btn, { Size = UDim2.fromOffset(76, 21) }, 0.15, Enum.EasingStyle.Back) end); if spec.fn then task.spawn(spec.fn) end end))
    end

    local r = { slot = slot, body = body, border = border, slotRef = slot, sheen = sheen, mkSheen = mkSheen, hover = false, st = st, spec = spec, flat = flat }
    rowsList[#rowsList + 1] = r

    local side = (parent == ColR) and 1 or -1
    local d = math.min((order - 1) * 0.032 + (side == 1 and 0.06 or 0), 0.55)
    -- A whole tab being built (CONTRIB.bulk, see renderContent): the rows appear finished and the content fades in as ONE group -
    -- per-row fades meant hundreds of tweens per tab switch. Only rows added one by one (a master switch flipped) animate themselves.
    if CONTRIB.bulk or (spec.t == "label" and order > 12) then
        if not flat then
            body.BackgroundTransparency = THEMES[mode].rowT
            st.Transparency = 0
        end
        return r
    end
    if AnimOn then body.Position = UDim2.fromOffset(-side * 24, 12) end
    local inScale = new("UIScale", { Scale = AnimOn and 0.9 or 1 }, body)
    fadeIn(body, 0.34, d, { [body] = true, [sheen or body] = true })
    task.delay(d, function()
        if not body.Parent then return end
        if not flat then tw(body, { BackgroundTransparency = r.hover and math.max(THEMES[mode].rowT - 0.12, 0) or THEMES[mode].rowT }, 0.35) end
        tw(body, { Position = UDim2.new() }, 0.55, Enum.EasingStyle.Back)
        tw(inScale, { Scale = 1 }, 0.55, Enum.EasingStyle.Back)
        strokeFn(0.35)
    end)
    task.delay(d + 0.3, function()
        if flat or not AnimOn or not body.Parent or r.hover or not sheen then return end
        local id = tick(); r.sheenId = id
        sheen.Position = UDim2.new(-0.8, 0, 0, 0)
        sheen.BackgroundTransparency = THEMES[mode].sheenT
        tw(sheen, { Position = UDim2.new(1.1, 0, 0, 0) }, 0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        task.delay(0.9, function() if r.sheenId == id and sheen.Parent then sheen.BackgroundTransparency = 1 end end)
    end)
    return r
end

-- ===== Screen Pals: the owners' 3D characters (also the ones sitting in Contributes) =====
-- Contributes: grab a sitting character with the mouse and take it out - it becomes a free pal; drop it on that owner's card to put it back.
-- Anywhere else: dropping a pal on a GUI element makes it SIT on that element's top edge (our menu, the game's GUI, Roblox's own UI),
-- legs dangling; it follows the element and gets up when the element disappears. Drop it on empty screen and it just walks around.
-- Settings > Interface > Screen Pals sends both of them walking around the whole screen (Pal Size, Pals Follow Mouse, Pal Chat).
-- Free pals meet each other (wave + chat) and notice the cursor. You: click = wave + hop, double click = sit, hold and drag = move it.
do
    local KEY_ON, KEY_SIZE, KEY_FOLLOW, KEY_CHAT = "Settings/Interface/Screen Pals", "Settings/Interface/Pal Size", "Settings/Interface/Pals Follow Mouse", "Settings/Interface/Pal Chat"
    local KEY_EMOTES, KEY_STYLES, KEY_FIGHTS = "Settings/Interface/Pal Emotes", "Settings/Interface/Pal Styles", "Settings/Interface/Pal Fights"
    local DEFS = { { roblox = "m4kerscript", x = 0.2, y = 0.8 }, { roblox = "neverioser", x = 0.6, y = 0.7 } }
    local ANIM = { fall = 507767968, sit = 2506281703 }   -- public default R15 animations
    -- Movement STYLES: Roblox's own animation packs (idle / walk / run). Every pal puts on a random one from time to time.
    -- (idle 507766388 is the calm default one; 507766666 is a jittery animation, do not use it)
    local STYLES = {
        default   = { idle = 507766388,  walk = 507777826,  run = 507767714 },
        ninja     = { idle = 656117400,  walk = 656121766,  run = 656118852 },
        cartoony  = { idle = 742637544,  walk = 742640026,  run = 742638842 },
        zombie    = { idle = 616158929,  walk = 616168032,  run = 616163682 },
        robot     = { idle = 616088211,  walk = 616095330,  run = 616091570 },
        levitate  = { idle = 616006778,  walk = 616013216,  run = 616010382 },
        werewolf  = { idle = 1083195517, walk = 1083178339, run = 1083216690 },
        vampire   = { idle = 1083445855, walk = 1083473930, run = 1083462077 },
        elder     = { idle = 845397899,  walk = 845403856,  run = 845386501 },
        mage      = { idle = 707742142,  walk = 707897309,  run = 707861613 },
        toy       = { idle = 782841498,  walk = 782843345,  run = 782842708 },
        superhero = { idle = 616111295,  walk = 616122287,  run = 616117076 },
        stylish   = { idle = 616136790,  walk = 616146177,  run = 616140816 },
        bubbly    = { idle = 910004836,  walk = 910034870,  run = 910025107 },
        astronaut = { idle = 891621366,  walk = 891667138,  run = 891636393 },
        knight    = { idle = 657595757,  walk = 657552124,  run = 657564596 },
        pirate    = { idle = 750781874,  walk = 750785693,  run = 750783738 },
    }
    local STYLE_NAMES = {}
    for k in pairs(STYLES) do if k ~= "default" then STYLE_NAMES[#STYLE_NAMES + 1] = k end end
    table.sort(STYLE_NAMES)
    -- Emotes (Roblox's free ones; the ones the account owns are added when the pals start). say = what the pal says while doing it.
    local EMOTES = {
        { n = "point",   id = 507770453,   say = "look over there!" },
        { n = "dance",   id = 507771019,   say = "♪" },
        { n = "dance 2", id = 507776043,   say = "♪ ♫" },
        { n = "dance 3", id = 507777268,   say = "♫ ♪" },
        { n = "cheer",   id = 507770677,   say = "yay!" },
        { n = "laugh",   id = 507770818,   say = "hahaha" },
        { n = "hello",   id = 10714359093, say = "hello!" },
        { n = "shy",     id = 10714369325, say = "uwu" },
        { n = "point 2", id = 10714395441, say = "you!" },
        { n = "shrug",   id = 10714374484, say = "idk ¯\\_(ツ)_/¯" },
        { n = "stadium", id = 10714356920, say = "let's go!!" },
    }
    local VW, VH, FOV, DIST, FEET, SEATROW = 130, 160, 30, 14.9, 134, 89   -- viewport size, camera, pixel rows of the feet / of the seat inside the viewport
    local KSP = game:GetService("KeyframeSequenceProvider")
    local GuiService = game:GetService("GuiService")
    local cache, pals, sg, loop, upConn = {}, {}, nil, nil, nil
    local rng = Random.new()

    local function sampler(id)
        if cache[id] ~= nil then return cache[id] or nil end
        local ok, ks = pcall(function() return KSP:GetKeyframeSequenceAsync("rbxassetid://" .. id) end)
        if not ok or not ks then cache[id] = false; return nil end
        local kfs = {}
        for _, k in ipairs(ks:GetKeyframes()) do
            local map = {}
            local function collect(p) map[p.Name] = p.CFrame; for _, c in ipairs(p:GetChildren()) do if c:IsA("Pose") then collect(c) end end end
            for _, p in ipairs(k:GetChildren()) do if p:IsA("Pose") then collect(p) end end
            kfs[#kfs + 1] = { t = k.Time, map = map }
        end
        table.sort(kfs, function(a, b) return a.t < b.t end)
        if #kfs == 0 then cache[id] = false; return nil end
        local len = kfs[#kfs].t
        local S = {}
        function S.pose(part, t)
            if len <= 0 then return kfs[1].map[part] end
            t = t % len
            local a, b = kfs[1], kfs[#kfs]
            for i = 1, #kfs do if kfs[i].t <= t then a = kfs[i]; b = kfs[i + 1] or kfs[1] end end
            local ca, cb = a.map[part], b.map[part]
            if not ca then return nil end
            if not cb then return ca end
            local span = (b.t > a.t) and (b.t - a.t) or (len - a.t + b.t)
            return ca:Lerp(cb, span > 0 and math.clamp((t - a.t) / span, 0, 1) or 0)
        end
        cache[id] = S
        return S
    end

    local function rig(p, uid)   -- build the character of the account and hang it in the viewport
        local ok, m = pcall(function() return Players:CreateHumanoidModelFromUserId(uid) end)
        if not ok or not m or not p.vf.Parent then return end
        if p.model then p.model:Destroy() end
        p.model = m
        for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored = true end end
        local root = m:FindFirstChild("HumanoidRootPart")
        m.Parent = p.vf
        pcall(function() game:GetService("ContentProvider"):PreloadAsync(m:GetDescendants()) end)
        local joints, order, done = {}, {}, { [root] = true }
        for _, d in ipairs(m:GetDescendants()) do
            local j
            if (d:IsA("Motor6D") or d:IsA("Weld")) and d.Part0 and d.Part1 then
                j = { obj = d, p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1, moves = d:IsA("Motor6D") }
            elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
                local a0, a1 = d.Attachment0, d.Attachment1
                if a0.Parent and a0.Parent:IsA("BasePart") and a1.Parent and a1.Parent:IsA("BasePart") then
                    j = { obj = d, p0 = a0.Parent, p1 = a1.Parent, c0 = a0.CFrame, c1 = a1.CFrame, moves = true }
                end
            end
            if j then joints[#joints + 1] = j end
        end
        local progress = true
        while progress do
            progress = false
            for _, j in ipairs(joints) do
                if done[j.p0] and not done[j.p1] then done[j.p1] = true; order[#order + 1] = j; progress = true
                elseif done[j.p1] and not done[j.p0] then done[j.p0] = true; j.rev = true; order[#order + 1] = j; progress = true end
            end
        end
        local rootCF0 = root.CFrame
        p.rigged = {
            apply = function(animId, t, waveT, yaw, drop, legs, fight)
                local S = animId and sampler(animId)
                for _, j in ipairs(order) do
                    if j.moves then
                        local nm, jn = j.p1.Name, j.obj.Name
                        local c = S and S.pose(nm, t)
                        if legs and (jn == "RightKnee" or jn == "LeftKnee") then   -- dangling legs: the shins swing alternately
                            c = (c or CFrame.new()) * CFrame.Angles(math.rad(-26 + 26 * math.sin(t * 3.4 + (jn == "RightKnee" and 0 or math.pi))), 0, 0)
                        end
                        if fight then
                            -- fighting stance: both fists up, the attacking arm throws a jab, the attacker may kick with the right leg
                            local isR, isL = (jn == "RightShoulder" or jn == "RightElbow"), (jn == "LeftShoulder" or jn == "LeftElbow")
                            local k = 0
                            if (isR or isL) and fight.arm and not fight.kick and jn:find(fight.arm) then k = fight.k or 0 end
                            local bob = 4 * math.sin(t * 6)
                            if jn == "RightShoulder" or jn == "LeftShoulder" then c = CFrame.Angles(math.rad(45 + 50 * k + bob), 0, math.rad(jn == "RightShoulder" and 6 or -6))
                            elseif jn == "RightElbow" or jn == "LeftElbow" then c = CFrame.Angles(math.rad(100 - 95 * k), 0, 0)
                            elseif fight.kick and jn == "RightHip" then c = CFrame.Angles(math.rad(10 + 70 * (fight.k or 0)), 0, 0)
                            elseif fight.kick and jn == "RightKnee" then c = CFrame.Angles(math.rad(-25 * (fight.k or 0)), 0, 0) end
                        end
                        if waveT and jn == "RightShoulder" then c = CFrame.Angles(math.rad(-25), 0, math.rad(128 + 6 * math.sin(waveT * 7)))
                        elseif waveT and jn == "RightElbow" then c = CFrame.Angles(math.rad(-20), 0, math.rad(24 * math.sin(waveT * 7)))
                        elseif waveT and jn == "RightWrist" then c = CFrame.Angles(0, 0, math.rad(14 * math.sin(waveT * 7 + 1))) end
                        j.obj.Transform = c or CFrame.new()
                    end
                end
                root.CFrame = CFrame.new(0, -(drop or 0), 0) * CFrame.Angles(0, yaw, 0) * rootCF0
                for _, j in ipairs(order) do
                    local tr = j.moves and j.obj.Transform or CFrame.new()
                    if j.rev then j.p0.CFrame = j.p1.CFrame * j.c1 * tr:Inverse() * j.c0:Inverse()
                    else j.p1.CFrame = j.p0.CFrame * j.c0 * tr * j.c1:Inverse() end
                end
            end,
        }
    end

    -- ---- GUI helpers: where does a dropped pal sit?
    local function absRect(d)   -- left, top, width, height in SCREEN pixels (AbsolutePosition starts below the top bar: add its height)
        local inset = GuiService:GetGuiInset().Y
        local ap, as = d.AbsolutePosition, d.AbsoluteSize
        return ap.X, ap.Y + inset, as.X, as.Y
    end
    local function shown(d)   -- visible all the way up, in an enabled ScreenGui
        local o = d
        while o and o ~= game do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("ScreenGui") and not o.Enabled then return false end
            o = o.Parent
        end
        return true
    end
    local function clippedOut(o, x, y)   -- is the screen point outside a clipping ancestor (ScrollingFrame / ClipsDescendants) of the element?
        local a = o.Parent
        while a and a ~= game do
            if a:IsA("GuiObject") and (a.ClipsDescendants or a:IsA("ScrollingFrame")) then
                local l, t, w, h = absRect(a)
                if x < l - 2 or x > l + w + 2 or y < t - 2 or y > t + h + 2 then return true end
            end
            a = a.Parent
        end
        return false
    end
    local function perchAt(x, y, W, H)   -- the element under the point to sit on (smallest sensible one in the top-most layer)
        local best, bestOrder, bestArea
        local function scan(root, order)
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("GuiObject") and d.Visible then
                    local l, t, w, h = absRect(d)
                    if w >= 70 and h >= 20 and not (w >= W * 0.9 and h >= H * 0.9) and x >= l and x <= l + w and y >= t and y <= t + h and shown(d) then
                        local solid = d.BackgroundTransparency < 0.95 or d:IsA("ImageLabel") or d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("ImageButton")
                        if solid then
                            local area = w * h
                            if not best or order > bestOrder or (order == bestOrder and area < bestArea) then best, bestOrder, bestArea = d, order, area end
                        end
                    end
                end
            end
        end
        local function layer(g) return g:IsA("ScreenGui") and g.Enabled and g ~= sg end
        pcall(function()   -- our own menu / overlays
            for _, g in ipairs(gethui():GetChildren()) do if layer(g) and g.Name:sub(1, 6) == "EXORA_" then scan(g, g.DisplayOrder + 1000) end end
        end)
        pcall(function()   -- the game's GUI
            for _, g in ipairs(Players.LocalPlayer.PlayerGui:GetChildren()) do if layer(g) then scan(g, g.DisplayOrder) end end
        end)
        pcall(function()   -- Roblox's own UI (player list, chat, ...)
            for _, g in ipairs(CoreGui:GetChildren()) do if layer(g) and g.Name ~= "RobloxGui" then scan(g, g.DisplayOrder - 500) end end
        end)
        return best
    end

    local function setState(p, st, dur)
        p.state = st; p.t0 = os.clock(); p.stateEnd = dur and (os.clock() + dur) or math.huge
    end
    local function say(p, text, dur)
        if Values[KEY_CHAT] == false then return end
        p.bub.Text = text; p.bub.Visible = true; p.bubEnd = os.clock() + (dur or 2.4)
    end
    local function wave(p, delay, dur)
        p.waveStart = os.clock() + (delay or 0); p.waveEnd = p.waveStart + (dur or 2.6)
    end
    local function emotesOn() return Values[KEY_EMOTES] ~= false end
    local function fightsOn() return Values[KEY_FIGHTS] ~= false end
    local HIT = { "hiyah!", "take that!", "ha!", "hmph!", "yaaa!", "bam!" }
    local OW = { "ow!", "oof", "ugh!", "not bad...", "ouch!" }
    local function startFight(p, q, ss)   -- two pals square up and trade punches and kicks, then one wins
        local now = os.clock()
        local dur = rng:NextNumber(6, 8)
        local left, right = p, q
        if p.x > q.x then left, right = q, p end
        local mid, my = (p.x + q.x) / 2, (p.y + q.y) / 2
        local winner = (rng:NextNumber() < 0.5) and left or right
        for _, x in ipairs({ left, right }) do
            x.tx = nil; x.emote = nil
            setState(x, "fight", dur)
            x.fight = { t0 = now, side = (x == left) and -1 or 1, mid = mid, my = my, win = (x == winner), lastHit = -1, cur = nil }
            x.kx = 0
        end
        left.face, right.face = 1, -1
        say(left, "hiyah!", 1.6); say(right, "bring it!", 1.6)
    end
    local function doEmote(p, e)   -- play an emote for a few loops, then back to normal
        e = e or EMOTES[rng:NextInteger(1, #EMOTES)]
        local S = sampler(e.id)
        local len = S and S.len or 2
        local dur = math.clamp(math.ceil(3.5 / math.max(len, 0.5)) * len, 2.5, 7)
        p.emote = e; p.tx = nil
        setState(p, "emote", dur)
        if e.say then say(p, e.say, math.min(dur, 3)) end
    end
    local function loadOwnedEmotes()   -- every emote the account owns (catalog emotes it bought / got) joins the pals' repertoire
        task.spawn(function()
            if EMOTES.ownedLoaded then return end
            EMOTES.ownedLoaded = true
            local req = (syn and syn.request) or request or http_request
            if not req or not Players.LocalPlayer then return end
            local okr, r = pcall(req, { Url = "https://inventory.roblox.com/v2/users/" .. Players.LocalPlayer.UserId .. "/inventory/61?limit=100&sortOrder=Asc", Method = "GET" })
            if not okr or not r or not r.Body then return end
            local okj, j = pcall(function() return HttpService:JSONDecode(r.Body) end)
            if not okj or not j or not j.data then return end
            local have = {}
            for _, e in ipairs(EMOTES) do have[e.id] = true end
            local added = 0
            for _, it in ipairs(j.data) do
                if added >= 24 then break end
                local nm = tostring(it.assetName or "")
                local lower = nm:lower()
                -- matching / pair emotes need a partner: skipped
                if not (lower:find("matching") or lower:find("hug") or lower:find("head pat") or lower:find("hold hand") or lower:find("%[%d/%d%]")) then
                    local okg, objs = pcall(function() return game:GetObjects("rbxassetid://" .. it.assetId) end)
                    local a = okg and objs and objs[1] and (objs[1]:IsA("Animation") and objs[1] or objs[1]:FindFirstChildWhichIsA("Animation", true))
                    local id = a and tonumber((a.AnimationId or ""):match("%d+"))
                    if id and not have[id] and sampler(id) then
                        have[id] = true; added = added + 1
                        EMOTES[#EMOTES + 1] = { n = nm, id = id, say = "*" .. nm:lower():gsub("%b[]", ""):gsub("^%s+", ""):gsub("%s+$", "") .. "*", owned = true }
                    end
                end
            end
        end)
    end
    local function setActive(p, on)   -- a pal is "out" (walking / sitting on a GUI); its seat in Contributes is empty meanwhile
        p.active = on and true or false
        p.frame.Visible = p.active
        if not p.active then p.bub.Visible = false; p.att = nil; p.drag = false end
        CONTRIB.away = CONTRIB.away or {}
        CONTRIB.away[p.def.roblox] = p.active or nil
    end

    local function newPal(def, idx)
        local p = { def = def, idx = idx, active = false, x = 0, y = -1000, face = (idx % 2 == 0) and 1 or -1, yaw = 0, drag = false, waveStart = 0, waveEnd = 0,
            hopEnd = 0, lastClick = 0, mouseCd = 0, socialCd = os.clock() + 6, bubEnd = 0, tx = nil, ty = nil, nextWave = os.clock() + 8,
            style = "default", nextStyle = os.clock() + rng:NextNumber(10, 20), emote = nil }
        p.frame = Instance.new("Frame"); p.frame.BackgroundTransparency = 1; p.frame.Size = UDim2.fromOffset(VW, VH); p.frame.Visible = false; p.frame.Parent = sg
        p.vf = Instance.new("ViewportFrame"); p.vf.BackgroundTransparency = 1; p.vf.Size = UDim2.fromScale(1, 1)
        p.vf.Ambient = Color3.fromRGB(235, 235, 240); p.vf.LightColor = Color3.new(1, 1, 1); p.vf.LightDirection = Vector3.new(-0.4, -0.8, -0.6)
        p.vf.Parent = p.frame
        local cam = Instance.new("Camera"); cam.FieldOfView = FOV
        cam.CFrame = CFrame.lookAt(Vector3.new(0, -0.3, -DIST), Vector3.new(0, -0.3, 0)); cam.Parent = p.vf; p.vf.CurrentCamera = cam
        p.hit = Instance.new("TextButton"); p.hit.Text = ""; p.hit.BackgroundTransparency = 1; p.hit.AutoButtonColor = false
        p.hit.Size = UDim2.fromScale(0.6, 0.85); p.hit.Position = UDim2.fromScale(0.2, 0.1); p.hit.ZIndex = 5; p.hit.Parent = p.frame
        p.hit.InputBegan:Connect(function(i)
            if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            local m = UIS:GetMouseLocation()
            p.drag = true; p.down = m; p.moved = false; p.att = nil; p.px = nil; p.falling = false
            p.dragDX, p.dragDY = p.x - m.X, p.y - m.Y
        end)
        -- speech bubble
        p.bub = Instance.new("TextLabel"); p.bub.AutomaticSize = Enum.AutomaticSize.XY; p.bub.AnchorPoint = Vector2.new(0.5, 1)
        p.bub.BackgroundColor3 = Color3.fromRGB(28, 28, 36); p.bub.BackgroundTransparency = 0.08; p.bub.TextColor3 = Color3.new(1, 1, 1)
        p.bub.TextSize = 13; p.bub.Font = Enum.Font.GothamMedium; p.bub.Visible = false; p.bub.ZIndex = 5000; p.bub.Text = ""
        local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 9); bc.Parent = p.bub
        local bp = Instance.new("UIPadding"); bp.PaddingLeft, bp.PaddingRight, bp.PaddingTop, bp.PaddingBottom = UDim.new(0, 9), UDim.new(0, 9), UDim.new(0, 5), UDim.new(0, 5); bp.Parent = p.bub
        local bs = Instance.new("UIStroke"); bs.Color = Color3.fromRGB(190, 170, 255); bs.Transparency = 0.5; bs.Thickness = 1; bs.Parent = p.bub
        p.bub.Parent = sg
        setState(p, "idle", 1)
        task.spawn(function()
            local uid = CONTRIB.uid(def.roblox)
            if uid then rig(p, uid) end
        end)
        return p
    end

    local function scale() return math.clamp((tonumber(Values[KEY_SIZE]) or 100) / 100, 0.5, 2) end
    local function find(name) for _, p in ipairs(pals) do if p.def.roblox == name then return p end end end

    local function stop()
        if loop then loop:Disconnect(); loop = nil end
        if upConn then upConn:Disconnect(); upConn = nil end
        for _, p in ipairs(pals) do CONTRIB.away = CONTRIB.away or {}; CONTRIB.away[p.def.roblox] = nil end
        if sg then sg:Destroy(); sg = nil end
        pals = {}
    end

    local GREET = { { "hey @%s!", "hi @%s o/" }, { "yo @%s", "sup @%s :)" }, { "look who's here, @%s", "hehe hi @%s" } }
    local SELF = { "hi!", "o/", "hey :)", "boo!", "what's up?", "hello!" }

    local function release(p, now, at)   -- the mouse button was let go while dragging (at: a point given by a script instead of the cursor)
        p.drag = false
        if not p.moved then   -- a click
            if now - p.lastClick < 0.4 then setState(p, "sit", 6); say(p, "*sits*", 1.5)
            elseif emotesOn() and rng:NextNumber() < 0.55 then p.hopEnd = now + 0.5; doEmote(p)   -- reacts with a random emote
            else wave(p, 0, 2.6); p.hopEnd = now + 0.5; say(p, SELF[rng:NextInteger(1, #SELF)], 2.2) end
            p.lastClick = now
            return
        end
        local m = at or UIS:GetMouseLocation()
        local W, H = sg.AbsoluteSize.X, sg.AbsoluteSize.Y
        -- dropped on its own seat in Contributes -> goes back
        local slot = CONTRIB.slots and CONTRIB.slots[p.def.roblox]
        if slot and slot.Parent and shown(slot) then
            local l, t, w, h = absRect(slot)
            if m.X >= l and m.X <= l + w and m.Y >= t - 120 and m.Y <= t + h then setActive(p, false); return end
        end
        local obj = perchAt(m.X, m.Y, W, H)
        if obj then
            local l, t, w, h = absRect(obj)
            ENV.EXORA_LASTPERCH = obj:GetFullName() .. " rect " .. math.floor(l) .. "," .. math.floor(t) .. "," .. math.floor(w) .. "," .. math.floor(h)   -- debug
            p.att = { obj = obj, ox = math.clamp(m.X - l, 24, math.max(w - 24, 24)) }
            p.px = nil; p.falling = false
            setState(p, "perch"); say(p, "nice seat :)", 1.8)
        else
            setState(p, "idle", 1.5); p.tx = nil
        end
    end

    local function start()
        if sg then return end
        sg = Instance.new("ScreenGui")
        sg.Name = "EXORA_pals_" .. HttpService:GenerateGUID(false):sub(1, 6); sg.ResetOnSpawn = false; sg.IgnoreGuiInset = true
        sg.DisplayOrder = 99990; sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        pcall(function() if syn and syn.protect_gui then syn.protect_gui(sg) end; sg.Parent = (gethui and gethui()) or CoreGui end)
        if not sg.Parent then sg.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
        for i, d in ipairs(DEFS) do pals[#pals + 1] = newPal(d, i) end
        local lastT = os.clock()

        upConn = UIS.InputEnded:Connect(function(i)
            if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            for _, p in ipairs(pals) do if p.drag then release(p, os.clock()) end end
        end)

        loop = RunService.Heartbeat:Connect(function()
            if not gui.Parent or not sg or not sg.Parent then stop(); return end   -- menu unloaded
            local anyActive = false
            for _, p in ipairs(pals) do if p.active then anyActive = true end end
            if not anyActive then stop(); return end   -- nobody is out: nothing to run
            local now = os.clock(); local dt = math.min(now - lastT, 0.1); lastT = now
            local W, H = sg.AbsoluteSize.X, sg.AbsoluteSize.Y
            if W < 100 or H < 100 then return end
            local s = scale()
            local m = UIS:GetMouseLocation()
            local pressed = UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            local follow = Values[KEY_FOLLOW] == true
            local feetMin, feetMax = VH * s * 0.9, H - 6

            for _, p in ipairs(pals) do
              if p.active then
                local ds = 0.72 + 0.28 * math.clamp(p.y / H, 0, 1)   -- smaller higher up (free pals)
                if p.att then ds = 1 end
                local ss = s * ds
                local fw, fh = VW * ss, VH * ss
                if p.y < -500 then p.x = (p.def.x or 0.5) * W; p.y = (p.def.y or 0.8) * H end

                if p.drag then
                    if not pressed then release(p, now)   -- the button was released without us hearing about it
                    else
                        if (m - p.down).Magnitude > 6 then p.moved = true end
                        p.x = m.X + p.dragDX; p.y = m.Y + p.dragDY
                        if p.state ~= "fall" then setState(p, "fall") end
                    end
                end

                local seatY   -- set while sitting on a GUI element
                if not p.drag and p.att then
                    -- ---- sitting on a GUI element: follow it, get up if it goes away
                    local o = p.att.obj
                    local ok = o and o.Parent and o:IsDescendantOf(game) and shown(o) and o.AbsoluteSize.X > 0
                    local tx, ty
                    if ok then
                        local l, t, w = absRect(o)
                        tx = l + math.min(p.att.ox, math.max(w - 20, 20)); ty = t
                        -- the seat has scrolled / been clipped out of view (a ScrollingFrame, a clipping window) or left the screen: it is gone
                        if ty < -10 or ty > H + 10 or tx < -10 or tx > W + 10 or clippedOut(o, tx, ty) then ok = false end
                    end
                    if ok then
                        -- follow the element smoothly (hover / press animations move it by a pixel or two: no shaking)
                        if not p.px then p.px, p.py = tx, ty end
                        local k = math.min(1, dt * 16)
                        p.px = p.px + (tx - p.px) * k; p.py = p.py + (ty - p.py) * k
                        if math.abs(tx - p.px) < 0.4 then p.px = tx end
                        if math.abs(ty - p.py) < 0.4 then p.py = ty end
                        p.x = p.px; seatY = p.py; p.y = p.py + 4
                        if p.state ~= "perch" then setState(p, "perch") end
                        if now > p.nextWave then p.nextWave = now + rng:NextNumber(7, 13); wave(p, 0, 2.2) end
                    else
                        -- the seat is gone: fall down from where it was and carry on walking
                        p.att = nil; p.px = nil
                        p.falling = true; p.vy = 0; p.landY = math.min(feetMax, p.y + rng:NextNumber(140, 340))
                        setState(p, "fall")
                    end
                elseif p.falling then
                    -- ---- falling off a seat that disappeared
                    p.vy = p.vy + 1800 * dt; p.y = p.y + p.vy * dt
                    if p.y >= (p.landY or feetMax) then p.y = p.landY or feetMax; p.falling = false; p.vy = 0; setState(p, "idle", 1.2) end
                elseif not p.drag then
                    -- ---- free pal: what to do next
                    local busy = (p.state == "chat") or (p.state == "emote") or (p.state == "fight") or (p.state == "sit" and now < p.stateEnd)
                    if (p.state == "chat" or p.state == "emote") and now >= p.stateEnd then setState(p, "idle", rng:NextNumber(1, 3)); busy = false end
                    -- from time to time: a new walking style (ninja, zombie, robot, ...)
                    if p.state ~= "emote" and now > p.nextStyle then
                        p.nextStyle = now + rng:NextNumber(20, 40)
                        if Values[KEY_STYLES] ~= false then
                            local ns = STYLE_NAMES[rng:NextInteger(1, #STYLE_NAMES)]
                            if rng:NextNumber() < 0.2 then ns = "default" end
                            p.style = ns
                            if ns ~= "default" then say(p, "style: " .. ns, 2.2) end
                        else p.style = "default" end
                    end
                    if Values[KEY_STYLES] == false then p.style = "default" end

                    -- ---- a fight with the other pal
                    if p.state == "fight" and p.fight then
                        local f = p.fight
                        local q
                        for _, o in ipairs(pals) do if o ~= p and o.active and o.state == "fight" then q = o end end
                        if not q or q.drag or q.att or not fightsOn() then p.fight = nil; setState(p, "idle", 1.5)   -- partner gone: fight over
                        elseif now >= p.stateEnd then
                            -- the end: the winner celebrates, the loser sits down for a moment
                            if f.win then say(p, "gg!", 2.2); doEmote(p, EMOTES[5])   -- cheer
                            else say(p, "ow... gg", 2.4); setState(p, "sit", 3.5) end
                            p.fight = nil
                        else
                            local gap = 90 * ss
                            local k = math.min(1, dt * 6)
                            p.x = p.x + (f.mid + f.side * gap / 2 - p.x) * k; p.y = p.y + (f.my - p.y) * k
                            p.kx = (p.kx or 0) * math.max(0, 1 - dt * 7)   -- the knock-back dies away
                            local ft = now - f.t0
                            local cyc = 0.55
                            local idx = math.floor(ft / cyc)
                            local u = (ft % cyc) / cyc
                            local attackerSide = (idx % 2 == 0) and -1 or 1
                            if attackerSide == f.side then   -- my turn to attack: jab (left / right) or every fourth turn a kick
                                local n = math.floor(idx / 2)
                                f.cur = { k = (u < 0.6) and math.sin(math.pi * u / 0.6) or 0, arm = (n % 2 == 0) and "Right" or "Left", kick = (n % 4 == 3) }
                            else
                                f.cur = nil
                                if f.lastHit ~= idx and u >= 0.3 then   -- the other one's blow lands now: knock-back + a cry
                                    f.lastHit = idx
                                    p.kx = f.side * 14 * ss
                                    if rng:NextNumber() < 0.5 then say(p, OW[rng:NextInteger(1, #OW)], 0.9) end
                                end
                                if f.lastHit ~= idx - 1 and u < 0.05 and rng:NextNumber() < 0.04 then say(p, HIT[rng:NextInteger(1, #HIT)], 0.9) end
                            end
                        end
                        busy = true
                    end
                    if p.state == "fall" then setState(p, "idle", 1.2); busy = false end

                    -- notices the cursor
                    if not busy and not follow and now > p.mouseCd then
                        local dx, dy = m.X - p.x, m.Y - (p.y - fh * 0.45)
                        if math.sqrt(dx * dx + dy * dy) < 130 * ss then
                            p.mouseCd = now + 18; p.face = dx >= 0 and 1 or -1
                            setState(p, "chat", 2.6); wave(p, 0, 2.4); say(p, SELF[rng:NextInteger(1, #SELF)], 2.2)
                            busy = true
                        end
                    end
                    -- meets the other pal
                    if not busy and now > p.socialCd then
                        for _, q in ipairs(pals) do
                            if q ~= p and q.active and not q.drag and not q.att and q.state ~= "chat" and now > q.socialCd then
                                local dx, dy = q.x - p.x, (q.y - p.y) * 1.6
                                if math.sqrt(dx * dx + dy * dy) < 170 * ss then
                                    p.socialCd, q.socialCd = now + 28, now + 28
                                    p.face = dx >= 0 and 1 or -1; q.face = -p.face
                                    local roll = rng:NextNumber()
                                    if fightsOn() and roll < 0.3 then
                                        startFight(p, q, ss)   -- they fight
                                    elseif emotesOn() and roll < 0.65 then
                                        -- a little party: both do the same emote together
                                        local dances = {}
                                        for _, e in ipairs(EMOTES) do if e.n:find("dance") or e.n == "cheer" or e.n == "laugh" or e.n == "stadium" or e.owned then dances[#dances + 1] = e end end
                                        local e = dances[rng:NextInteger(1, math.max(#dances, 1))] or EMOTES[2]
                                        p.face, q.face = 0 + (dx >= 0 and 1 or -1), -(dx >= 0 and 1 or -1)
                                        doEmote(p, e); doEmote(q, e)
                                        say(p, "party time!", 2.2)
                                        task.delay(0.8, function() if q.bub and q.bub.Parent then say(q, "yesss @" .. p.def.roblox, 2.2) end end)
                                    else
                                        setState(p, "chat", 3.4); setState(q, "chat", 3.4)
                                        wave(p, 0, 2.2); wave(q, 1.0, 2.2)
                                        local g = GREET[rng:NextInteger(1, #GREET)]
                                        say(p, g[1]:format(q.def.roblox), 2.2)
                                        task.delay(1.1, function() if q.bub and q.bub.Parent then say(q, g[2]:format(p.def.roblox), 2.2) end end)
                                    end
                                    busy = true
                                    break
                                end
                            end
                        end
                    end

                    if follow and not busy then
                        -- stays beside the cursor
                        p.tx = m.X + ((p.idx == 1) and -80 or 80) * ss; p.ty = m.Y + 70 * ss
                        if p.state ~= "walk" and math.abs(p.tx - p.x) + math.abs(p.ty - p.y) > 40 * ss then setState(p, "walk") end
                        if p.state == "walk" and math.abs(p.tx - p.x) + math.abs(p.ty - p.y) < 8 * ss then setState(p, "idle") end
                        if p.state == "idle" then
                            p.face = (m.X >= p.x) and 1 or -1
                            if now > p.nextWave then p.nextWave = now + rng:NextNumber(8, 14); wave(p, 0, 2.2) end
                        end
                    elseif p.state == "walk" and p.tx then
                        -- walking to the target (below)
                    elseif not busy and now > p.stateEnd then
                        -- idle / sit finished: pick a new place (sometimes next to the other pal)
                        local other
                        for _, q in ipairs(pals) do if q ~= p and q.active and not q.att then other = q end end
                        if other and now > p.socialCd and rng:NextNumber() < 0.4 then
                            p.tx = other.x + rng:NextNumber(-90, 90) * ss; p.ty = other.y + rng:NextNumber(-20, 20)
                        else
                            p.tx = rng:NextNumber(fw * 0.5, W - fw * 0.5); p.ty = rng:NextNumber(feetMin, feetMax)
                        end
                        if emotesOn() and rng:NextNumber() < 0.35 then doEmote(p) else setState(p, "walk", 20) end
                    end

                    if p.state == "walk" and p.tx then
                        local dx, dy = p.tx - p.x, p.ty - p.y
                        local d = math.sqrt(dx * dx + dy * dy)
                        local step = (follow and 150 or 80) * ss * dt
                        if d <= step + 1 then
                            p.x, p.y = p.tx, p.ty
                            if not follow then
                                p.tx = nil
                                local roll = rng:NextNumber()
                                if emotesOn() and roll < 0.45 then doEmote(p)                 -- arrived: celebrate / dance / laugh ...
                                else setState(p, (roll < 0.65) and "sit" or "idle", rng:NextNumber(2, 5)) end
                            end
                        else
                            p.x = p.x + dx / d * step; p.y = p.y + dy / d * step
                            if math.abs(dx) > 4 then p.face = dx > 0 and 1 or -1 end
                        end
                        if now > p.stateEnd and not follow then p.tx = nil; setState(p, "idle", 2) end
                    end
                end

                if not seatY then
                    p.x = math.clamp(p.x, fw * 0.3, W - fw * 0.3)
                    p.y = math.clamp(p.y, feetMin, feetMax + fh * 0.1)
                end

                -- ---- draw
                local hop = (p.hopEnd > now) and math.sin((1 - (p.hopEnd - now) / 0.5) * math.pi) * 45 * ss or 0
                p.frame.Size = UDim2.fromOffset(fw, fh)
                local topY = seatY and (seatY - SEATROW * ss) or (p.y - FEET * ss - hop)
                p.frame.Position = UDim2.fromOffset(math.floor(p.x + (p.kx or 0) - fw / 2 + 0.5), math.floor(topY + 0.5))   -- whole pixels: no sub-pixel shimmer (kx: fight knock-back)
                p.frame.ZIndex = seatY and 20000 or math.floor(p.y)
                p.hit.ZIndex = 5
                if p.bubEnd > now then
                    p.bub.Position = UDim2.fromOffset(p.x, topY + fh * 0.12)
                else p.bub.Visible = false end
                if p.rigged then
                    local st = p.state
                    local target = (st == "walk") and p.face * math.rad(90) or ((st == "sit" or st == "perch") and p.face * math.rad(15)) or (st == "fight" and p.face * math.rad(75)) or p.face * math.rad(35)
                    p.yaw = p.yaw + (target - p.yaw) * math.min(1, dt * 9)   -- turns smoothly instead of snapping
                    local waveT = (now >= p.waveStart and now < p.waveEnd) and (now - p.waveStart) or nil
                    local sty = STYLES[p.style] or STYLES.default
                    local anim
                    if st == "perch" then anim = ANIM.sit
                    elseif st == "walk" then anim = follow and sty.run or sty.walk
                    elseif st == "emote" and p.emote then anim = p.emote.id
                    elseif st == "sit" or st == "fall" then anim = ANIM[st]
                    else anim = sty.idle end
                    local fightArg = (st == "fight" and p.fight) and (p.fight.cur or { k = 0 }) or nil
                    p.rigged.apply(anim, now - p.t0, waveT, p.yaw, (st == "sit") and 2.0 or 0, st == "perch", fightArg)
                end
              end
            end
        end)
    end

    ENV.EXORA_PALS = function(on)   -- Settings switch: everybody out / everybody in
        if on then
            start()
            if emotesOn() then loadOwnedEmotes() end
            for _, p in ipairs(pals) do if not p.active then setActive(p, true); p.y = -1000 end end
        else
            for _, p in ipairs(pals) do setActive(p, false) end
            stop()
        end
    end
    ENV.EXORA_PALS_GRAB = function(name)   -- a sitting character in Contributes was picked up with the mouse
        start()
        local p = find(name)
        if not p then return end
        local s = scale()
        local m = UIS:GetMouseLocation()
        setActive(p, true); p.att = nil; p.tx = nil; p.px = nil; p.falling = false
        p.x, p.y = m.X, m.Y + 70 * s
        p.drag = true; p.down = m; p.moved = true; p.dragDX, p.dragDY = 0, 70 * s
        setState(p, "fall")
    end
    ENV.EXORA_PALS_PROBE = function(name, n)   -- debug: frame-by-frame motion of one pal (position, state, turn)
        local p = find(name); if not p then return "no pal" end
        local rows, c = {}, nil
        c = RunService.Heartbeat:Connect(function()
            local ap = p.frame.AbsolutePosition
            local head = p.model and p.model:FindFirstChild("UpperTorso")
            rows[#rows + 1] = string.format("%.1f,%.1f %s yaw=%.3f face=%d torsoY=%.3f", ap.X, ap.Y, tostring(p.state), p.yaw, p.face, head and head.Position.Y or 0)
            if #rows >= n then c:Disconnect() end
        end)
        task.wait(n / 55 + 0.5)
        return rows
    end
    ENV.EXORA_PALS_FIGHT = function()   -- start a fight between the two pals right now (both come out if they are in their seats)
        start()
        for _, p in ipairs(pals) do if not p.active then setActive(p, true); p.y = -1000 end end
        local a, b = pals[1], pals[2]
        if a and b then
            local W, H = sg.AbsoluteSize.X, sg.AbsoluteSize.Y
            a.x, a.y, b.x, b.y = W * 0.4, H * 0.7, W * 0.6, H * 0.7
            a.att, b.att, a.drag, b.drag, a.falling, b.falling = nil, nil, false, false, false, false
            startFight(a, b, 1)
        end
    end
    ENV.EXORA_PALS_EMOTELIST = function()   -- debug: the emotes the pals know
        local t = {}
        for _, e in ipairs(EMOTES) do t[#t + 1] = (e.owned and "[own] " or "") .. e.n .. "=" .. e.id end
        return table.concat(t, ", ")
    end
    ENV.EXORA_PALS_STATE = function()   -- debug: what every pal is doing
        local t = {}
        for _, p in ipairs(pals) do
            t[#t + 1] = string.format("%s active=%s state=%s style=%s emote=%s att=%s x=%d y=%d", p.def.roblox, tostring(p.active), tostring(p.state),
                tostring(p.style), p.emote and p.emote.n or "-", p.att and (p.att.obj and p.att.obj.Name or "?") or "nil", p.x, p.y)
        end
        return table.concat(t, " | ")
    end
    ENV.EXORA_PALS_DROP = function(name, x, y)   -- put a pal down at a screen point by script (same as dragging it there)
        start()
        local p = find(name)
        if not p then return end
        setActive(p, true); p.att = nil; p.tx = nil
        p.x, p.y = x, y + 70 * scale(); p.moved = true
        release(p, os.clock(), Vector2.new(x, y))
    end
    task.delay(3, function() if Values[KEY_ON] and not sg then ENV.EXORA_PALS(true) end end)   -- remembered from the saved config
end

local renderToken, fadeUntil = 0, 0
-- Rebuilds the rows of the current tab (or the search results).
-- The whole content is ONE CanvasGroup (ContentFx): the old rows fade out and the new ones fade in through its GroupTransparency -
-- one tween instead of a few hundred - and the new rows are built against a time budget, a few per frame, so a tab switch never
-- costs a long frame (building 20 rows at once used to take ~50 ms).
local function renderContent(fresh)
    closePopup()
    renderToken = renderToken + 1
    local myToken = renderToken

    -- rows on their way out (this tab's, plus whatever an earlier switch has not finished taking apart yet)
    CONTRIB.leaving = CONTRIB.leaving or {}
    local leaving = CONTRIB.leaving
    local hadRows = #rowsList > 0
    for _, r in ipairs(rowsList) do
        leaving[#leaving + 1] = r
        -- the owners' 3D characters / avatar pictures (+ glow and shadow) vanish at once; the character itself is parked for the next visit
        if r.spec and r.spec.roblox then
            for _, d in ipairs(r.slot:GetDescendants()) do
                if d:IsA("ViewportFrame") then
                    d:SetAttribute("gone", true)
                    local uid, mdl = d:GetAttribute("uid"), d:FindFirstChildOfClass("Model")
                    if uid and mdl then
                        CONTRIB.parked = CONTRIB.parked or {}
                        if CONTRIB.parked[uid] then pcall(function() CONTRIB.parked[uid]:Destroy() end) end
                        mdl:SetAttribute("own", nil); mdl.Parent = nil; CONTRIB.parked[uid] = mdl
                    end
                end
                if d:IsA("ViewportFrame") or (d:IsA("ImageLabel") and (d.ZIndex == 19 or d.ZIndex == 20)) then d.Visible = false end
            end
        end
    end
    rowsList = {}

    local function build()
        if myToken ~= renderToken then return end
        local specsL, specsR = {}, {}
        if query ~= "" then
            local q = query:lower()
            local n = 0
            for _, s in ipairs(FLAT) do
                if s.l:lower():find(q, 1, true) then
                    n = n + 1
                    if n % 2 == 1 then specsL[#specsL + 1] = s else specsR[#specsR + 1] = s end
                end
            end
        else
            local tb = PAGES[page].tabs[tab]
            specsL, specsR = tb.left, tb.right
        end
        -- rows keep their original index as LayoutOrder, so a row that appears later slots into the right place;
        -- settings whose master toggle is off are not built at all (search shows everything)
        local searching = query ~= ""
        local queue = {}   -- left / right alternately: the tab fills from the top
        for i = 1, math.max(#specsL, #specsR) do
            local sl, sr = specsL[i], specsR[i]
            if sl and (searching or not sl.dep or sl.dep()) then queue[#queue + 1] = { sl, ColL, i } end
            if sr and (searching or not sr.dep or sr.dep()) then queue[#queue + 1] = { sr, ColR, i } end
        end
        Empty.Visible = (#specsL + #specsR == 0)
        Content.CanvasPosition = Vector2.new(0, 0)
        local k = 1
        local BUDGET = 0.003   -- seconds of row building per frame (at least one row)
        local function step()
            local t0 = os.clock()
            CONTRIB.bulk = true
            while k <= #queue do
                local q = queue[k]; k = k + 1
                local ok, e = pcall(buildRow, q[1], q[2], q[3])
                if not ok then warn("EXORA row: " .. tostring(e)) end
                if os.clock() - t0 > BUDGET then break end
            end
            CONTRIB.bulk = false
        end
        step()
        if AnimOn then tw(ContentFx, { GroupTransparency = 0 }, 0.2, Enum.EasingStyle.Quad) else ContentFx.GroupTransparency = 0 end
        if k <= #queue then
            task.spawn(function()
                while k <= #queue do
                    task.wait()   -- the NEXT frame (Heartbeat:Wait() would still be this one when we were resumed by a timer)
                    if myToken ~= renderToken or not Content.Parent then return end
                    step()
                end
                relayoutColumns()
            end)
        end
        task.defer(relayoutColumns)
    end

    if AnimOn and not fresh and (hadRows or CONTRIB.outBusy) then
        -- Fade the group out, take the old rows apart a few per frame (destroying a whole tab at once costs ~5-8 ms plus the engine's
        -- own clean-up), then build whatever tab is wanted BY THEN. One pipeline at a time: a second switch during it only replaces
        -- what will be built, so old and new rows can never be on screen together.
        CONTRIB.buildNow = build
        if not CONTRIB.outBusy then
            CONTRIB.outBusy = true
            local OUT = 0.1
            tw(ContentFx, { GroupTransparency = 1 }, OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.delay(OUT * AnimMul, function()
                while #leaving > 0 do
                    local t0 = os.clock()
                    while #leaving > 0 do
                        table.remove(leaving).slot:Destroy()
                        if os.clock() - t0 > 0.0025 then break end
                    end
                    task.wait()   -- next frame
                end
                CONTRIB.outBusy = false
                local b = CONTRIB.buildNow
                CONTRIB.buildNow = nil
                if b then b() end
            end)
        end
    else
        for i = #leaving, 1, -1 do leaving[i].slot:Destroy(); leaving[i] = nil end
        CONTRIB.buildNow = nil
        build()
    end
end
-- A master toggle / dropdown changed: add the settings that now apply, remove the ones that do not (animated)
function syncDeps()
    if query ~= "" or not PAGES[page] then return end
    local tb = PAGES[page].tabs[tab]
    local have = {}
    for _, r in ipairs(rowsList) do if r.spec then have[r.spec] = r end end
    local changed = false
    local function pass(list, col)
        for i, s in ipairs(list) do
            local want = not s.dep or s.dep()
            local r = have[s]
            if want and not r then
                buildRow(s, col, i); changed = true
            elseif not want and r then
                changed = true
                for k, x in ipairs(rowsList) do if x == r then table.remove(rowsList, k); break end end
                local side = (col == ColR) and 1 or -1
                local us = new("UIScale", { Scale = 1 }, r.body)
                tw(us, { Scale = 0.92 }, 0.18, Enum.EasingStyle.Quad)
                tw(r.body, { Position = UDim2.fromOffset(side * 20, 0) }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                fadeOut(r.slot, 0.18, 0)
                tw(r.slot, { Size = UDim2.new(1, 0, 0, 0) }, 0.24, Enum.EasingStyle.Quad)
                task.delay(0.26, function() r.slot:Destroy(); task.defer(relayoutColumns) end)
            end
        end
    end
    pass(tb.left, ColL); pass(tb.right, ColR)
    if changed then task.delay(0.08, relayoutColumns); task.delay(0.35, relayoutColumns) end
end

local function updateReflection()
    for _, g in ipairs(ghosts) do g.slot.Visible = false end
    if true then return end
    local twoCols = ColR.Position.X.Offset > ColL.Position.X.Offset
    for i, col in ipairs({ ColL, ColR }) do
        local gh = ghosts[i]

        local best
        for _, r in ipairs(rowsList) do
            if r.slot.Parent == col and r.body.Parent then
                if not best or r.slot.LayoutOrder > best.slot.LayoutOrder then best = r end
            end
        end

        gh.slot.Visible = best ~= nil and (twoCols or i == 2)
        local showDot, showBar, showBox = false, false, false
        if best and best.body.Parent then
            local bx = best.body.AbsolutePosition.X
            local knob, thumb

            for _, d in ipairs(best.body:GetChildren()) do
                if d:IsA("TextButton") and d.AnchorPoint == Vector2.new(1, 0.5) then
                    showBox = true
                    gh.box.BackgroundColor3 = d.BackgroundColor3
                    gh.box.Position = UDim2.fromOffset((d.AbsolutePosition.X - bx) / UI, 14)
                    gh.box.Size = UDim2.fromOffset(d.AbsoluteSize.X / UI, d.AbsoluteSize.Y / UI)
                end
            end
            for _, d in ipairs(best.body:GetDescendants()) do
                if d:IsA("Frame") and d.BackgroundTransparency < 0.8 and not d:FindFirstAncestor("Neon") then
                    local s = d.AbsoluteSize / UI
                    if math.abs(s.X - s.Y) < 0.6 and d:FindFirstChildOfClass("UICorner") then
                        if math.abs(s.X - 8) < 1 then knob = d elseif s.X >= 9 and s.X <= 14 then thumb = d end
                    end
                end
            end
            if knob then
                showDot = true
                gh.dot.BackgroundColor3 = knob.BackgroundColor3
                gh.dot.Position = UDim2.fromOffset((knob.AbsolutePosition.X + knob.AbsoluteSize.X / 2 - bx) / UI, 14)
            elseif thumb and thumb.Parent then
                local trk = thumb.Parent
                local tx = (thumb.AbsolutePosition.X + thumb.AbsoluteSize.X / 2 - bx) / UI
                local sx = (trk.AbsolutePosition.X - bx) / UI
                showDot, showBar = true, true
                gh.dot.BackgroundColor3 = thumb.BackgroundColor3
                gh.dot.Position = UDim2.fromOffset(tx, 14)
                gh.bar.BackgroundColor3 = thumb.BackgroundColor3
                gh.bar.Position = UDim2.fromOffset(sx, 14)
                gh.bar.Size = UDim2.fromOffset(math.max(tx - sx, 0), 3)
            end
        end
        gh.dot.Visible, gh.bar.Visible, gh.box.Visible = showDot, showBar, showBox
    end
end

local els = {}
local layout, refreshRail, refreshTabs, setPage, setTab, setMode

local function makeEl(id, size, active)
    local f = new("Frame", { Name = id, BackgroundTransparency = 1, Size = size, Active = active or false, ZIndex = 5 }, Root)
    local us = new("UIScale", { Scale = 1 }, f)
    local el = { id = id, frame = f, scale = us, x = 0, y = 0, w = size.X.Offset, h = size.Y.Offset }
    els[id] = el
    return el
end

local function pill(parent, r)
    corner(parent, r)
    reg(parent, "BackgroundColor3", "pill"); reg(parent, "BackgroundTransparency", "pillT")
    local s = new("UIStroke", { Thickness = 1, Transparency = 0 }, parent)
    iridescent(s, math.random(0, 180), 0)
    return s
end

local LogoMark, LogoMarkScale, LogoShine, LogoText
local LOGO_W, LOGO_H = 104, 28
do
    local el = makeEl("logo", UDim2.fromOffset(LOGO_W, LOGO_H))
    local ic = icon(el.frame, A.exora and "exora" or "logo", 24, "text")
    ic.Position = UDim2.fromOffset(12, LOGO_H / 2)
    LogoMark = ic
    LogoMarkScale = new("UIScale", { Scale = 1 }, ic)
    local l = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(29, -1), Size = UDim2.new(1, -29, 1, 0), Text = "exora",
        TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left }, el.frame)
    setFont(l, Enum.FontWeight.ExtraBold); reg(l, "TextColor3", "text")
    LogoText = l

    l:GetPropertyChangedSignal("TextBounds"):Connect(function() if layout then layout(0) end end)
    LogoShine = new("UIGradient", { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.42, Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(0.5, C(190, 160, 255)), ColorSequenceKeypoint.new(0.58, Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)) }), Rotation = 20, Offset = Vector2.new(-1, 0) }, l)
    el.arrange = function() return LOGO_W, LOGO_H end
end

do
    local el = makeEl("search", UDim2.fromOffset(150, 24), true)
    pill(el.frame, nil); el.frame.BackgroundTransparency = 0
    reg(el.frame, "BackgroundTransparency", "pillT")
    local ic = icon(el.frame, "search", 11, "sub"); ic.Position = UDim2.fromOffset(13, 12)
    track(el.frame.MouseEnter:Connect(function() playIcon("search", ic) end))
    local tb = new("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -32, 1, 0), Text = "",
        PlaceholderText = "Search settings", TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 6,
        ClipsDescendants = true, TextTruncate = Enum.TextTruncate.AtEnd }, el.frame)
    setFont(tb); reg(tb, "TextColor3", "text"); reg(tb, "PlaceholderColor3", "sub")
    local last = 0
    track(tb:GetPropertyChangedSignal("Text"):Connect(function()
        last = last + 1
        local mine = last
        task.delay(0.18, function()
            if mine == last then query = tb.Text; renderContent() end
        end)
    end))
    track(tb.Focused:Connect(function() playIcon("search", ic); tw(el.frame, { BackgroundTransparency = math.max(THEMES[mode].pillT - 0.12, 0) }, 0.2) end))
    track(tb.FocusLost:Connect(function() tw(el.frame, { BackgroundTransparency = THEMES[mode].pillT }, 0.2) end))
    el.arrange = function(orient, availW) return availW or 150, 22 end
end

local THW = 46
local themeOrigin = nil
-- Theme switch: a wave leaves the clicked button and sweeps the WHOLE screen. Nothing changes colour until the wave edge
-- touches it: every themed element (menu rows, rail, tabs, and all the overlay windows - keybinds, watermark, preview, radar)
-- is scheduled by applyTheme for the moment the expanding edge reaches the closest point of its rectangle.
local function themeWipe(apply)
    if not AnimOn then apply(); return end
    local holder = gui.Parent
    local old = holder and holder:FindFirstChild("EXORA_wave")
    if old then old:Destroy() end
    local wg = new("ScreenGui", { Name = "EXORA_wave", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10001,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, holder)

    local gp, gs = gui.AbsolutePosition, gui.AbsoluteSize
    local origin = themeOrigin or (Root.AbsolutePosition + Root.AbsoluteSize / 2)
    themeOrigin = nil
    local Rmax = 0
    for _, c in ipairs({ gp, gp + Vector2.new(gs.X, 0), gp + Vector2.new(0, gs.Y), gp + gs }) do Rmax = math.max(Rmax, (c - origin).Magnitude) end
    Rmax = Rmax + 40
    local D = 0.95

    local function nearest(o)   -- distance from the wave origin to the closest point of the object's rectangle (0 if the origin is inside it)
        local g = o
        while g and not g:IsA("GuiObject") do g = g.Parent end
        if not g then return 0 end
        local p, s = g.AbsolutePosition, g.AbsoluteSize
        local dx = math.max(p.X - origin.X, 0, origin.X - (p.X + s.X))
        local dy = math.max(p.Y - origin.Y, 0, origin.Y - (p.Y + s.Y))
        return math.sqrt(dx * dx + dy * dy)
    end
    -- the ring grows with Quad-Out: radius(t) = Rmax * (1 - (1 - t/D)^2)  =>  it reaches distance d at t = D * (1 - sqrt(1 - d/Rmax))
    ENV.EXORA_WAVE = { D = D, delay = function(o) return D * (1 - math.sqrt(1 - math.clamp(nearest(o) / Rmax, 0, 1))) end }
    apply()
    ENV.EXORA_WAVE = nil

    local lo = origin - gp
    local function ring(thick, col, trans, fill)
        local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(lo.X, lo.Y), Size = UDim2.fromOffset(0, 0),
            BackgroundColor3 = THEMES[mode].tint, BackgroundTransparency = fill or 1 }, wg)
        corner(f)
        local s = new("UIStroke", { Thickness = thick, Color = col, Transparency = trans }, f)
        return f, s
    end
    local disc, edge = ring(3, C(196, 170, 255), 0.05, 0.9)        -- the leading edge (+ a faint tint of the new theme behind it)
    local halo, hs = ring(14, C(176, 150, 255), 0.9)                -- a soft glow riding just behind the edge
    tw(disc, { Size = UDim2.fromOffset(Rmax * 2, Rmax * 2) }, D, Enum.EasingStyle.Quad)
    task.delay(0.05, function() if halo.Parent then tw(halo, { Size = UDim2.fromOffset(Rmax * 2, Rmax * 2) }, D, Enum.EasingStyle.Quad) end end)
    task.delay(D * 0.7, function()
        if not disc.Parent then return end
        tw(disc, { BackgroundTransparency = 1 }, 0.4, Enum.EasingStyle.Sine)
        tw(edge, { Transparency = 1 }, 0.35, Enum.EasingStyle.Sine)
        tw(hs, { Transparency = 1 }, 0.35, Enum.EasingStyle.Sine)
    end)
    task.delay(D + 0.9, function() if wg.Parent then wg:Destroy() end end)
end
do
    local el = makeEl("theme", UDim2.fromOffset(THW, 20), true)
    local trackF = new("Frame", { Size = UDim2.fromOffset(46, 20) }, el.frame)
    pill(trackF, nil)
    local thumb = new("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(0, 0), ZIndex = 5 }, el.frame)
    corner(thumb)
    local btns = {}
    for i, key in ipairs({ "dark", "light" }) do
        local b = new("TextButton", { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset((i - 1) * 26, 0), BackgroundTransparency = 1, ZIndex = 6, AutoButtonColor = false }, el.frame)
        corner(b)
        local ic, prop = icon(b, key == "dark" and "moon" or "sun", 11)
        ic.Position = UDim2.fromScale(0.5, 0.5)
        btns[key] = { b = b, ic = ic, prop = prop }
        popFx(b, 1.12)
        track(b.MouseButton1Click:Connect(function()
            if tick() - (el.lastDrag or 0) > 0.25 then

                if mode ~= key and AnimOn then
                    ic.Rotation = -200
                    tw(ic, { Rotation = 0 }, 0.7, Enum.EasingStyle.Back)
                    local us = ic:FindFirstChild("PopS") or new("UIScale", { Name = "PopS", Scale = 1 }, ic)
                    us.Scale = 0.4
                    tw(us, { Scale = 1 }, 0.6, Enum.EasingStyle.Back)
                    tw(thumb, { Size = UDim2.fromOffset(32, 16) }, 0.12, Enum.EasingStyle.Quad)
                    task.delay(0.12, function() tw(thumb, { Size = UDim2.fromOffset(20, 20) }, 0.45, Enum.EasingStyle.Back) end)
                    local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((i - 1) * 26 + 10, 10),
                        Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, ZIndex = 7 }, el.frame)
                    corner(ring)
                    local rs = new("UIStroke", { Thickness = 2, Color = C(176, 150, 255), Transparency = 0.1 }, ring)
                    tw(ring, { Size = UDim2.fromOffset(52, 52) }, 0.6, Enum.EasingStyle.Quint)
                    tw(rs, { Transparency = 1 }, 0.6, Enum.EasingStyle.Sine)
                    task.delay(0.65, function() ring:Destroy() end)
                    themeOrigin = ic.AbsolutePosition + ic.AbsoluteSize / 2
                end
                setMode(key)
            end
        end))
        tip(b, key == "dark" and "Dark theme" or "Light theme", "right")
    end

    el.refresh = function(t)
        local th = THEMES[mode]
        thumb.BackgroundColor3 = th.accent
        tw(thumb, { Position = UDim2.fromOffset(mode == "dark" and 0 or 26, 0) }, (t or 0) > 0 and 0.55 or 0, Enum.EasingStyle.Back)
        for key, o in pairs(btns) do
            local on = (key == mode)
            tw(o.ic, { [o.prop] = on and th.accentInk or th.sub }, t)
        end
        return true
    end
    hook(el.refresh, el.frame)
    el.arrange = function() return THW, 20 end
end

do
    local el = makeEl("tabs", UDim2.fromOffset(200, 24), true)
    el.btns = {}

    local rimStroke = pill(el.frame, nil)
    el.rimGrad = rimStroke:FindFirstChildOfClass("UIGradient")
    new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), C(150, 150, 150)), Rotation = 90 }, el.frame)
    local P, BH = 4, 22

    el.moveSlider = function(t)
        local b, sl = el.btns[tab], el.slider
        if not (b and b.pw and sl) then return end

        local props = { Position = UDim2.fromOffset(b.px + b.pw / 2, b.py + BH / 2), Size = UDim2.fromOffset(b.pw, BH) }
        if not el.slidePlaced then
            el.slidePlaced = true
            tw(sl, props, 0)
            local th = THEMES[mode]
            sl.BackgroundTransparency = 1
            tw(sl, { BackgroundTransparency = th.tabOnT }, 0.3)
            if el.sliderRing then el.sliderRing.Transparency = 1; tw(el.sliderRing, { Transparency = 0 }, 0.3) end
        else
            tw(sl, props, (t and t > 0) and t or 0.38, Enum.EasingStyle.Quint)
        end
    end
    el.arrange = function(orient, availW, t)
        local x, y = P, P

        local pad = 26
        if orient == "h" and availW then
            local need = P * 2
            for _, b in ipairs(el.btns) do need = need + math.ceil(textW(b.name, 11)) + 2 end
            pad = clamp(math.floor((availW - need) / math.max(#el.btns, 1)), 10, 26)
        end
        if el.rimGrad then el.rimGrad.Rotation = (orient == "h") and 0 or 90 end

        local cr = el.frame:FindFirstChildOfClass("UICorner")
        if cr then cr.CornerRadius = (orient == "h") and UDim.new(1, 0) or UDim.new(0, 14) end
        for _, b in ipairs(el.btns) do
            local bc = b.btn:FindFirstChildOfClass("UICorner")
            if bc then bc.CornerRadius = (orient == "h") and UDim.new(1, 0) or UDim.new(0, 10) end
        end
        for i, b in ipairs(el.btns) do
            local w = math.ceil(textW(b.name, 11)) + pad
            if orient == "v" then w = availW - P * 2 end
            b.px, b.py, b.pw = x, y, w
            tw(b.btn, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, BH) }, t)
            if orient == "h" then x = x + w + 2 else y = y + BH + 4 end
        end
        if el.slider then
            local sc = el.slider:FindFirstChildOfClass("UICorner")
            if sc then sc.CornerRadius = (orient == "h") and UDim.new(1, 0) or UDim.new(0, 10) end
        end
        el.moveSlider(t)
        if orient == "h" then return math.max(x - 2 + P, 20), BH + P * 2 end
        return availW, math.max(y - 4 + P, BH + P * 2)
    end
end

local function tabPill(btn)
    corner(btn)
    reg(btn, "BackgroundColor3", "tabFill"); reg(btn, "BackgroundTransparency", "tabFillT")
    local fill = new("UIGradient", { Rotation = 60 }, btn)
    local rim = new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
    reg(rim, "Color", "tabRim")
    local rg = new("UIGradient", { Rotation = 22 }, rim)

    local hg = nil
    local function seq(a, b, span)
        return NumberSequence.new({
            NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(span, 1),
            NumberSequenceKeypoint.new(1 - span, 1), NumberSequenceKeypoint.new(1, b),
        })
    end
    local function paint()
        local th = THEMES[mode]
        fill.Color = ColorSequence.new(Color3.new(1, 1, 1), th.tabFillEnd)

        rg.Transparency = seq(th.tabRimT, th.tabRimT2, 0.13)
        if hg then hg.Transparency = seq(clamp(th.tabRimT + 0.16, 0, 1), clamp(th.tabRimT2 + 0.1, 0, 1), 0.11) end
        return btn.Parent ~= nil
    end
    paint(); hook(paint, btn)
    return rim, rg
end

function refreshTabs(animate)
    local el = els.tabs

    for _, b in ipairs(el.btns) do
        if animate then
            local old = b.btn
            old.Active = false
            fadeOut(old, 0.18)
            task.delay(0.2, function() old:Destroy() end)
        else
            b.btn:Destroy()
        end
    end
    el.btns = {}
    if el.slider then el.slider:Destroy() end
    el.slidePlaced = false
    do
        local sl = new("Frame", { Size = UDim2.fromOffset(80, 22), ZIndex = 5, BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5) }, el.frame)
        corner(sl)
        el.sliderScale = new("UIScale", { Scale = 1 }, sl)
        local sring = new("UIStroke", { Thickness = 1, Transparency = 0 }, sl)
        iridescent(sring, 0, 0)
        el.slider, el.sliderRing = sl, sring
        hook(function(t)
            local th = THEMES[mode]
            sl.BackgroundColor3 = th.tabOn
            if el.slidePlaced then tw(sl, { BackgroundTransparency = th.tabOnT }, t) end
            return sl.Parent ~= nil
        end, sl)
    end
    for i, tb in ipairs(PAGES[page].tabs) do

        local btn = new("TextButton", { Size = UDim2.fromOffset(80, 22), ZIndex = 6, BackgroundTransparency = 1 }, el.frame)
        corner(btn)
        local ring = { Transparency = 1 }
        local lbl = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(1, 1), TextSize = 11, ZIndex = 7, Text = tb.name }, btn)
        setFont(lbl, Enum.FontWeight.Medium)
        local lblScale = new("UIScale", { Scale = 1 }, lbl)
        local rec = { btn = btn, lbl = lbl, name = tb.name }
        local function refresh(t)
            local th, on = THEMES[mode], (tab == i)
            tw(lbl, { TextColor3 = on and th.text or th.sub }, t)
            return btn.Parent ~= nil
        end
        refresh(0); hook(refresh, btn); rec.refresh = refresh
        track(btn.MouseButton1Click:Connect(function() if tick() - (el.lastDrag or 0) > 0.25 then setTab(i) end end))

        track(btn.MouseEnter:Connect(function()
            rec.over = true
            if tab ~= i then tw(lbl, { TextColor3 = THEMES[mode].text }, 0.12) end
            tw(lblScale, { Scale = 1.07 }, 0.18, Enum.EasingStyle.Back)
            if tab == i and el.sliderScale then tw(el.sliderScale, { Scale = 1.07 }, 0.18, Enum.EasingStyle.Back) end
        end))
        track(btn.MouseLeave:Connect(function()
            rec.over = false
            if tab ~= i then tw(lbl, { TextColor3 = THEMES[mode].sub }, 0.12) end
            tw(lblScale, { Scale = 1 }, 0.22, Enum.EasingStyle.Back)
            if tab == i and el.sliderScale then tw(el.sliderScale, { Scale = 1 }, 0.22, Enum.EasingStyle.Back) end
        end))
        if animate then fadeIn(btn, 0.25, 0.16 + (i - 1) * 0.05) end
        el.btns[i] = rec
        if el.attach then el.attach(btn) end
    end
end

do
    local BTN, GAP, HB = 34, 6, 26
    local el = makeEl("rail", UDim2.fromOffset(46, 250), true)
    local rimStroke = pill(el.frame, 23)

    el.rimGrad = rimStroke:FindFirstChildOfClass("UIGradient")
    el.fillGrad = new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), C(150, 150, 150)), Rotation = 90 }, el.frame)
    el.expanded = false
    el.btns, el.divs = {}, {}
    for i = 1, 2 do
        local d = new("Frame", { Size = UDim2.fromOffset(16, 1), ZIndex = 6 }, el.frame)
        reg(d, "BackgroundColor3", "divider"); reg(d, "BackgroundTransparency", "dividerT")

        new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0),
            NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) }) }, d)
        el.divs[i] = d
    end
    for i, pg in ipairs(PAGES) do
        local b = new("TextButton", { Size = UDim2.fromOffset(BTN, BTN), ZIndex = 6, BackgroundTransparency = 1 }, el.frame)
        corner(b)
        popFx(b, 1.06)
        local ring = new("UIStroke", { Thickness = 1, Transparency = 1 }, b)
        iridescent(ring, 20 + i * 30, 0)
        local ic, prop = icon(b, pg.icon, 17)
        ic.Position = UDim2.fromScale(0.5, 0.5)
        local lbl = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -36, 1, 0),
            Text = pg.name, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, ZIndex = 7 }, b)
        setFont(lbl, Enum.FontWeight.Medium)

        el.btns[i] = { b = b, ic = ic, prop = prop, lbl = lbl, name = pg.name, ring = ring }
        track(b.MouseEnter:Connect(function() playIcon(pg.icon, ic) end))
        track(b.MouseButton1Click:Connect(function() if tick() - (el.lastDrag or 0) > 0.25 then playIcon(pg.icon, ic); setPage(i) end end))
        tip(b, pg.name, "right")
    end

    el.openW = 128
    el.curW = railOpen and el.openW or 46
    el.expanded = el.curW > 46
    el.sides = {}
    for k = 1, 2 do
        local s = new("Frame", { Name = "SideGrip", BackgroundTransparency = 1, ZIndex = 10, Active = true }, el.frame)
        track(s.InputBegan:Connect(function(i)
            if i.UserInputType ~= Enum.UserInputType.MouseButton1 or dragState or moveState or resizeState then return end
            el.expanded = not el.expanded
            el.curW = el.expanded and el.openW or 46
            el.lastDrag = tick()
            layout(0.35)
            if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
        end))
        el.sides[k] = s
    end
    function refreshRail(t)
        local th = THEMES[mode]
        for i, o in ipairs(el.btns) do
            local on = (i == page)
            o.b.BackgroundColor3 = th.tabOn
            tw(o.b, { BackgroundTransparency = on and th.tabOnT or 1 }, t)
            tw(o.ring, { Transparency = on and 0 or 1 }, t)
            tw(o.ic, { [o.prop] = on and th.text or th.sub }, t)
            tw(o.lbl, { TextColor3 = on and th.text or th.sub }, t)
        end
        return true
    end
    hook(refreshRail, el.frame)

    local function off(i, g)
        local o = (i - 1) * (BTN + (g or GAP))
        if i > 2 then o = o + 8 end
        if i > 5 then o = o + 8 end
        return o
    end

    local function showLabel(o, on, t)
        if on and not o.lbl.Visible then
            o.lbl.TextTransparency = 1
            o.lbl.Visible = true
            local d = (t and t > 0) and t * 0.45 or 0
            task.delay(d, function()
                tw(o.lbl, { TextTransparency = 0 }, 0.2)
            end)
        elseif not on then
            o.lbl.Visible = false
        end
    end
    el.arrange = function(orient, availW, t, labels, availH)
        local n = #el.btns

        if el.rimGrad then el.rimGrad.Rotation = (orient == "v") and 90 or 0 end
        for _, d in ipairs(el.divs) do d:FindFirstChildOfClass("UIGradient").Rotation = (orient == "v") and 0 or 90 end
        if orient == "v" then

            local RWIDE = el.curW
            local bw = RWIDE - 12
            local TOP = 0
            local g = GAP
            if availH and 12 + off(n, g) + BTN > availH then
                g = math.max(0, GAP - math.ceil((12 + off(n, g) + BTN - availH) / (n - 1)))
            end
            local railH = 12 + TOP + off(n, g) + BTN

            for k, s in ipairs(el.sides) do
                s.Visible = true
                s.Size = UDim2.fromOffset(12, railH - 12)
                s.Position = UDim2.fromOffset(k == 1 and -6 or (RWIDE - 6), 6)
            end
            for i, o in ipairs(el.btns) do
                showLabel(o, labels and true or false, t)
                o.lbl.Position = UDim2.fromOffset(32, 0)
                tw(o.b, { Position = UDim2.fromOffset(6, 6 + TOP + off(i, g)), Size = UDim2.fromOffset(bw, BTN) }, t)
                o.ic.Position = UDim2.fromOffset(BTN / 2, BTN / 2)
                o.ic.Size = UDim2.fromOffset(17, 17)
                o.lbl.TextSize = 11
            end
            el.divs[1].Visible, el.divs[2].Visible = n > 2, n > 5   -- a divider only where buttons follow it
            local dw = RWIDE - 22
            tw(el.divs[1], { Position = UDim2.fromOffset(11, 6 + TOP + off(3, g) - 5), Size = UDim2.fromOffset(dw, 1) }, t)
            tw(el.divs[2], { Position = UDim2.fromOffset(11, 6 + TOP + off(6, g) - 5), Size = UDim2.fromOffset(dw, 1) }, t)
            return RWIDE, railH
        end
        local x = 6
        el.divs[1].Visible, el.divs[2].Visible = false, false
        for i, o in ipairs(el.btns) do
            local tight = labels == "tight"
            local compact = labels == "compact" or tight
            local w = labels and (tight and (22 + math.ceil(textW(o.name, 9)) + 6) or compact and (26 + math.ceil(textW(o.name, 10)) + 10) or (30 + math.ceil(textW(o.name, 10)) + 20)) or HB
            o.ic.Size = UDim2.fromOffset(14, 14)
            o.lbl.TextSize = tight and 9 or 10
            showLabel(o, labels and true or false, t)
            o.lbl.Position = UDim2.fromOffset(tight and 22 or compact and 26 or 30, 0)
            tw(o.b, { Position = UDim2.fromOffset(x, 5), Size = UDim2.fromOffset(w, HB) }, t)
            o.ic.Position = labels and UDim2.fromOffset(HB / 2, HB / 2) or UDim2.fromScale(0.5, 0.5)
            x = x + w + (tight and 3 or labels and 4 or GAP)
            if not labels and (i == 2 or i == 5) and i < n then
                local d = el.divs[i == 2 and 1 or 2]
                d.Visible = true
                tw(d, { Position = UDim2.fromOffset(x + 2, 10), Size = UDim2.fromOffset(1, 16) }, t)
                x = x + 6
            end
        end
        if labels then el.divs[1].Visible, el.divs[2].Visible = false, false end
        for k, s in ipairs(el.sides) do
            s.Visible = true
            s.Size = UDim2.fromOffset(12, HB)
            s.Position = UDim2.fromOffset(k == 1 and -6 or (x + 2 - 6), 5)
        end
        return x + 2, HB + 10
    end
end

local ZoneFrames = {}

local function columnOn(side) return Z.tabs == side or Z.search == side or Z.theme == side end
local function zoneRects(id)
    local m = 6
    if id == "rail" then
        local r = {
            in_left   = { m, 52, 52, H - 110 }, in_right = { W - m - 52, 52, 52, H - 110 },
            in_top    = { W / 2 - 120, 46, 240, 44 },
            in_bottom = { W / 2 - 120, H - 54, 240, 48 },
            out_left  = { -70, H / 2 - 100, 58, 200 }, out_right = { W + 12, H / 2 - 100, 58, 200 },
            out_top   = { W / 2 - 150, -58, 300, 48 }, out_bottom = { W / 2 - 150, H + 10, 300, 48 },
        }
        if columnOn("left") then r.in_left = nil end
        if columnOn("right") then r.in_right = nil end
        return r
    end
    local r = {
        top = { m, m, W - 2 * m, 40 }, left = { m, 52, 130, H - 110 }, right = { W - m - 130, 52, 130, H - 110 },
        bottom = { m, H - m - 40, W - 2 * m, 40 },
    }
    if Z.rail == "in_left" then r.left = nil end
    if Z.rail == "in_right" then r.right = nil end
    return r
end
local ZONE_LABEL = { top = "Top bar", left = "Left", right = "Right", bottom = "Bottom bar",
    in_left = "Left", in_right = "Right", in_top = "Top", in_bottom = "Bottom",
    out_left = "Float left", out_right = "Float right", out_top = "Float top", out_bottom = "Float bottom" }

local function nearestZone(id, p)
    local best, bd, ba
    for name, r in pairs(zoneRects(id)) do
        local dx = math.max(r[1] - p.X, 0, p.X - (r[1] + r[3]))
        local dy = math.max(r[2] - p.Y, 0, p.Y - (r[2] + r[4]))
        local d = math.sqrt(dx * dx + dy * dy)
        local a = r[3] * r[4]
        if not best or d < bd - 0.01 or (math.abs(d - bd) < 0.01 and a < ba) then best, bd, ba = name, d, a end
    end
    return best
end

local function showZones(id)
    for _, f in pairs(ZoneFrames) do f:Destroy() end
    ZoneFrames = {}
    for name, r in pairs(zoneRects(id)) do
        local f = new("Frame", { Position = UDim2.fromOffset(r[1], r[2]), Size = UDim2.fromOffset(r[3], r[4]), BackgroundTransparency = 1, ZIndex = 2 }, Root)
        corner(f, 14)
        f.BackgroundColor3 = THEMES[mode].zone
        local s = new("UIStroke", { Thickness = 1.5, Color = THEMES[mode].zone, Transparency = 1 }, f)
        local l = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = ZONE_LABEL[name], TextSize = 10,
            TextColor3 = THEMES[mode].zone, TextTransparency = 1, ZIndex = 3, TextWrapped = true }, f)
        setFont(l, Enum.FontWeight.SemiBold)
        tw(f, { BackgroundTransparency = 0.92 }, 0.25); tw(s, { Transparency = 0.7 }, 0.25); tw(l, { TextTransparency = 0.45 }, 0.25)
        ZoneFrames[name] = f
        f:SetAttribute("stroke", true)
    end
end

local function highlightZone(name)
    for n, f in pairs(ZoneFrames) do
        local on = (n == name)
        tw(f, { BackgroundTransparency = on and 0.78 or 0.92 }, 0.12)
        local s = f:FindFirstChildOfClass("UIStroke")
        if s then tw(s, { Transparency = on and 0.15 or 0.7 }, 0.12) end
        local l = f:FindFirstChildOfClass("TextLabel")
        if l then tw(l, { TextTransparency = on and 0 or 0.45 }, 0.12) end
    end
end

local function hideZones()
    for _, f in pairs(ZoneFrames) do
        local fr = f
        tw(fr, { BackgroundTransparency = 1 }, 0.2)
        local s = fr:FindFirstChildOfClass("UIStroke"); if s then tw(s, { Transparency = 1 }, 0.2) end
        local l = fr:FindFirstChildOfClass("TextLabel"); if l then tw(l, { TextTransparency = 1 }, 0.2) end
        task.delay(0.25, function() fr:Destroy() end)
    end
    ZoneFrames = {}
end

local function place(id, x, y, w, h, t)
    local el = els[id]
    el.x, el.y, el.w, el.h = x, y, w, h
    if dragState and dragState.active and dragState.el == el then return end
    tw(el.frame, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, t)
end

local Sep = new("Frame", { Size = UDim2.fromOffset(1, 18), ZIndex = 5, Visible = false }, Root)
reg(Sep, "BackgroundColor3", "divider"); reg(Sep, "BackgroundTransparency", "dividerT")

local Sep2 = new("Frame", { Size = UDim2.fromOffset(1, 18), ZIndex = 5, Visible = false }, Root)
reg(Sep2, "BackgroundColor3", "divider"); reg(Sep2, "BackgroundTransparency", "dividerT")

for _, s in ipairs({ Sep, Sep2 }) do
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.18, 0.35),
        NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.82, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, s)
end

local HLine = new("Frame", { Size = UDim2.fromOffset(100, 1), ZIndex = 5, Visible = false }, Root)
reg(HLine, "BackgroundColor3", "divider"); reg(HLine, "BackgroundTransparency", "dividerT")

hook(function() HLine.BackgroundTransparency = clamp(THEMES[mode].dividerT + 0.06, 0, 1); return HLine.Parent ~= nil end)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.18, 0.35),
    NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.82, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, HLine)

local VLine = new("Frame", { Size = UDim2.fromOffset(1, 100), ZIndex = 5, Visible = false }, Root)
reg(VLine, "BackgroundColor3", "divider"); reg(VLine, "BackgroundTransparency", "dividerT")
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.05, 0.3),
    NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.95, 0.3), NumberSequenceKeypoint.new(1, 0.9) }) }, VLine)

local HLine2 = new("Frame", { Size = UDim2.fromOffset(100, 1), ZIndex = 5, Visible = false }, Root)
reg(HLine2, "BackgroundColor3", "divider"); reg(HLine2, "BackgroundTransparency", "dividerT")
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.35),
    NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.88, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, HLine2)

function layout(t)
    t = t == nil and 0.38 or t
    if Z.rail == "in_left" and columnOn("left") then Z.rail = "out_left" end
    if Z.rail == "in_right" and columnOn("right") then Z.rail = "out_right" end
    local m, RW, RWH = 10, 46, 36
    local top, left, right, bottom = {}, {}, {}, {}
    for _, id in ipairs({ "tabs", "search", "theme" }) do
        local zn = Z[id]
        local list = (zn == "top" and top) or (zn == "left" and left) or (zn == "bottom" and bottom) or right
        list[#list + 1] = id
    end
    local logoZ
    if #top > 0 then logoZ = "top"
    elseif #bottom > 0 then logoZ = "bottom"
    elseif #left > 0 or #right > 0 then logoZ = (#left >= #right) and "left" or "right"
    else logoZ = "top" end
    local hasHeader = (logoZ == "top")
    local hasFooter = (#bottom > 0)
    Sep.Visible = false; Sep2.Visible = false
    local Ht = 30
    HLine.Visible = hasHeader
    if hasHeader then
        tw(HLine, { Position = UDim2.fromOffset(2, m + Ht + 8), Size = UDim2.fromOffset(math.max(W - 4, 10), 1) }, t)
    end
    local rz = Z.rail

    local railTopY = m + (hasHeader and (Ht + 8) or 0) + ((hasHeader and rz == "in_top") and 9 or 0)
    local y0 = railTopY + ((rz == "in_top") and (RWH + 6) or 0)
    local footerY = H - m - Ht
    local yb = H - m - (hasFooter and (Ht + 8) or 0) - ((rz == "in_bottom") and (RWH + 6) or 0)
    local xl, xr = m, W - m
    local railX

    local SW = (rz == "in_left" or rz == "in_right") and els.rail.curW or RW
    if rz == "in_left" then railX = m; xl = xl + SW + 8 end
    if rz == "in_right" then railX = W - m - SW; xr = xr - SW - 8 end

    local vlx = (rz == "in_left" and (xl + 1)) or (rz == "in_right" and (xr - 1)) or nil
    local colW = 118
    local leftX, rightX
    if #left > 0 or logoZ == "left" then leftX = xl; xl = xl + colW + 8 end
    if #right > 0 or logoZ == "right" then rightX = xr - colW; xr = rightX - 8 end

    if not vlx and leftX then vlx = xl - 1
    elseif not vlx and rightX then vlx = xr - 1 end

    local railRow = rz == "in_top"
    HLine2.Visible = railRow
    if railRow then
        local hx = (leftX and (xl - 1)) or 2
        local hr = (rightX and (xr - 1)) or (W - 2)
        tw(HLine2, { Position = UDim2.fromOffset(hx, railTopY + RWH + 8), Size = UDim2.fromOffset(math.max(hr - hx, 10), 1) }, t)
    end
    VLine.Visible = vlx ~= nil
    if vlx then
        local column = leftX or rightX
        local vy
        if column and not hasHeader then vy = m + 6
        elseif railRow then vy = railTopY + RWH + 8
        else vy = y0 + 4 end
        local ve = column and (H - m - 6) or yb
        tw(VLine, { Position = UDim2.fromOffset(vlx, vy), Size = UDim2.fromOffset(1, math.max(ve - vy - 4, 20)) }, t)
    end
    Content.Visible = true

    local cy = (rz == "in_top") and railTopY or y0
    local extra = y0 - cy
    if extra ~= contentTopExtra then contentTopExtra = extra; task.defer(relayoutColumns); task.defer(updateContentFade) end
    local cw_, ch_ = math.max(xr - xl, 50), math.max(yb - cy - REFL_H, 50)
    tw(ContentFx, { Position = UDim2.fromOffset(xl, cy), Size = UDim2.fromOffset(cw_, ch_) }, t)
    tw(FadeBottom, { Position = UDim2.fromOffset(xl, cy + ch_ - 10), Size = UDim2.fromOffset(cw_ - 8, 10) }, t)
    tw(Reflect, { Position = UDim2.fromOffset(xl, cy + ch_), Size = UDim2.fromOffset(cw_, REFL_H) }, t)

    local function has(list, id) for _, v in ipairs(list) do if v == id then return true end end return false end

    local function bar(list, by, withLogo)
        local lx = m + 4
        if withLogo then
            place("logo", lx, by + (Ht - LOGO_H) / 2, LOGO_W, LOGO_H, t)

            local textEnd = LOGO_W
            if LogoText and LogoText.TextBounds.X > 0 then textEnd = 29 + LogoText.TextBounds.X / UI end
            Sep.Visible = true
            tw(Sep, { Position = UDim2.fromOffset(lx + textEnd + 12, by + (Ht - 18) / 2) }, t)
            lx = lx + textEnd + 12 + 1 + 12
        end
        local rx = W - m - 4
        if has(list, "theme") then
            place("theme", rx - THW, by + (Ht - 20) / 2, THW, 20, t)
            if withLogo then

                Sep2.Visible = true
                tw(Sep2, { Position = UDim2.fromOffset(rx - THW - 11, by + (Ht - 18) / 2) }, t)
                rx = rx - THW - 22
            else
                rx = rx - THW - 10
            end
        end
        local tabsW = 0
        if has(list, "tabs") then

            local room = rx - lx - (has(list, "search") and (30 + 10) or 0)
            local w, h = els.tabs.arrange("h", room, t)
            place("tabs", lx, by + (Ht - h) / 2, w, h, t)
            tabsW = w
        end
        if has(list, "search") then
            local sw = clamp(rx - (lx + tabsW + 10), 30, 160)
            local sbox = els.search.frame:FindFirstChildOfClass("TextBox")
            if sbox then sbox.PlaceholderText = sw < 100 and "" or "Search settings" end
            place("search", rx - sw, by + (Ht - 22) / 2, sw, 22, t)
        end
    end
    if hasHeader then bar(top, m, true) end
    if hasFooter then bar(bottom, footerY, logoZ == "bottom") end

    local function column(x, list, side)
        local y = y0
        local innerW = colW
        if logoZ == side then
            if rz == "in_top" then

                place("logo", x + 2, railTopY + (RWH - LOGO_H) / 2, LOGO_W, LOGO_H, t)
            else
                place("logo", x + 2, y, LOGO_W, LOGO_H, t); y = y + LOGO_H + 12
            end
        end
        for _, id in ipairs({ "search", "tabs" }) do
            if has(list, id) then
                local w, h = els[id].arrange("v", innerW, t)
                place(id, x, y, w, h, t)
                y = y + h + 8
            end
        end
        if has(list, "theme") then place("theme", x + (innerW - THW) / 2, H - m - (hasFooter and (Ht + 8) or 0) - 20, THW, 20, t) end
    end
    if leftX then column(leftX, left, "left") end
    if rightX then column(rightX, right, "right") end

    do
        local el = els.rail
        local horiz = (rz == "in_top" or rz == "in_bottom" or rz == "out_top" or rz == "out_bottom")

        local inside = (rz == "in_left" or rz == "in_right")
        local labels = el.expanded
        local availH = inside and math.max(yb - y0, 80) or (H - 12)
        local availW = (rz == "in_top" or rz == "in_bottom") and math.max(xr - xl, 80) or (W + 400)
        local w, h = el.arrange(horiz and "h" or "v", nil, t, labels, availH)
        if horiz and labels and w > availW then w, h = el.arrange("h", nil, t, "compact", availH) end
        if horiz and labels and w > availW then w, h = el.arrange("h", nil, t, "tight", availH) end
        if horiz and labels and w > availW then w, h = el.arrange("h", nil, t, false, availH) end
        local x, y
        if inside then
            x = (rz == "in_right") and (W - m - w) or railX; y = y0 + (yb - y0 - h) / 2
        elseif rz == "in_top" then

            x = xl + (xr - xl - w) / 2; y = railTopY
        elseif rz == "in_bottom" then
            x = xl + (xr - xl - w) / 2; y = H - m - h - (hasFooter and (Ht + 8) or 0)
        elseif rz == "out_left" then x = -w - 14; y = (H - h) / 2
        elseif rz == "out_right" then x = W + 14; y = (H - h) / 2
        elseif rz == "out_top" then x = (W - w) / 2; y = -h - 14
        else x = (W - w) / 2; y = H + 14 end
        place("rail", x, y, w, h, t)
    end
end

local function winPos(m) return Vector2.new(m.X - Root.AbsolutePosition.X, m.Y - Root.AbsolutePosition.Y) / UI end

local function attachDrag(el)
    local function begin(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        if dragState or resizeState or moveState then return end

        if el.id == "rail" and railEdgeHover then return end
        local m = mousePos()
        dragState = { el = el, start = m, active = false }
    end
    el.attach = function(obj) track(obj.InputBegan:Connect(begin)) end
    track(el.frame.InputBegan:Connect(begin))
    for _, d in ipairs(el.frame:GetDescendants()) do
        if d:IsA("GuiButton") then track(d.InputBegan:Connect(begin)) end
    end
end
for _, id in ipairs({ "tabs", "search", "theme", "rail" }) do attachDrag(els[id]) end

refreshTabs()

local function startDrag()
    local el = dragState.el
    dragState.active = true
    local m = mousePos()
    local p = winPos(m)
    dragState.grab = Vector2.new(clamp(p.X - el.frame.Position.X.Offset, 0, el.w), clamp(p.Y - el.frame.Position.Y.Offset, 0, el.h))
    el.frame.ZIndex = 30
    tw(el.scale, { Scale = 1.06 }, 0.15, Enum.EasingStyle.Back)
    showZones(el.id)
end

local function updateDrag()
    local el = dragState.el
    local p = winPos(mousePos())
    el.frame.Position = UDim2.fromOffset(p.X - dragState.grab.X, p.Y - dragState.grab.Y)
    local z = nearestZone(el.id, p)
    if z ~= dragState.zone then dragState.zone = z; highlightZone(z) end
end

local function endDrag()
    local el = dragState.el
    el.lastDrag = tick()
    for _, e in pairs(els) do e.lastDrag = tick() end
    el.frame.ZIndex = 5
    tw(el.scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
    if dragState.zone then

        if el.id == "tabs" or el.id == "search" or el.id == "theme" then
            Z.tabs, Z.search, Z.theme = dragState.zone, dragState.zone, dragState.zone
        else
            Z[el.id] = dragState.zone
            if el.id == "rail" and dragState.zone == "out_top" then
                el.expanded = true
                el.curW = el.openW
            end
        end
    end
    dragState = nil
    hideZones()
    layout(0.42)
    if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
end

track(Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 and not dragState and not resizeState
        and not railEdgeHover then
        local m = mousePos()
        moveState = { grab = m - winTL }
    end
end))

local Grip = new("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -5, 1, -5), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, ZIndex = 20 }, Root)
do
    local g = icon(Grip, "resize", 9, "sub"); g.Position = UDim2.fromScale(0.5, 0.5); g.Rotation = 0
    local gs = (A.resize and g) or g
    track(Grip.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 and not dragState then
            resizeState = { start = mousePos(), w = W, h = H }
        end
    end))
    track(Grip.MouseEnter:Connect(function() tw(g, { Size = UDim2.fromOffset(12, 12) }, 0.12) end))
    track(Grip.MouseLeave:Connect(function() tw(g, { Size = UDim2.fromOffset(9, 9) }, 0.12) end))
end

track(UIS.InputChanged:Connect(function(i)
    if i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local m = mousePos()
    if sliderDrag then sliderDrag.move(m.X, m.Y) end
    if dragState then
        if not dragState.active and (m - dragState.start).Magnitude > 6 then startDrag() end
        if dragState.active then updateDrag() end
    elseif resizeState then
        W = clamp(resizeState.w + (m.X - resizeState.start.X) / UI, 470, 1100)
        H = clamp(resizeState.h + (m.Y - resizeState.start.Y) / UI, 280, 760)
        applyWindow(); layout(0)
    elseif moveState then
        winTL = m - moveState.grab
        applyWindow()
    end
end))

track(UIS.InputEnded:Connect(function(i)
    if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
    if sliderDrag then if sliderDrag.done then sliderDrag.done() end; fire(sliderDrag.spec); sliderDrag = nil end
    if dragState then
        if dragState.active then endDrag() else dragState = nil end
    end
    if resizeState then resizeState = nil; if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end end
    if moveState then moveState = nil; if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end end
end))

local blur = Lighting:FindFirstChild("EXORA_Blur") or new("BlurEffect", { Name = "EXORA_Blur", Size = 0 }, Lighting)
function setBlurFn()
    local on = visible and Values["Settings/Interface/Background Blur"]
    tw(blur, { Size = on and Values["Settings/Interface/Blur Strength"] or 0 }, 0.4)
end
local fxToken = 0
-- Open / close: a restrained "develop" - the window comes up from 96 % to full size while a veil in the panel's own colour clears
-- (open, 0.28 s), and sinks back the same way (close, 0.16 s). No tilt, no bounce, no sweep line; the header pills and the rail
-- settle together with the window. The rows are not rebuilt: the menu comes back exactly as it was left.
local function curtain(reveal, dur, done)
    local old = Root:FindFirstChild("OpenFx")
    if old then old:Destroy() end
    local fx = new("Frame", { Name = "OpenFx", Size = UDim2.fromScale(1, 1), BackgroundColor3 = (mode == "light") and C(228, 231, 228) or C(8, 8, 12),
        BackgroundTransparency = reveal and 0.08 or 1, ZIndex = 60, Active = false }, Root)
    corner(fx, 22)
    local mine = fxToken
    local function fin()
        if mine == fxToken and reveal and fx.Parent then fx:Destroy() end
        if done then done() end
    end
    local t = tw(fx, { BackgroundTransparency = reveal and 1 or 0.08 }, dur, Enum.EasingStyle.Quad, reveal and Enum.EasingDirection.Out or Enum.EasingDirection.In)
    if t then t.Completed:Connect(fin) else fin() end
end

local function openFx(initial)
    fxToken = fxToken + 1
    Root.Visible = true
    Root.Rotation = 0
    local parts = { "logo", "tabs", "search", "theme", "rail" }
    if not AnimOn then
        local old = Root:FindFirstChild("OpenFx")
        if old then old:Destroy() end
        Scale.Scale = UI
        for _, id in ipairs(parts) do
            if els[id] and els[id].scale then els[id].scale.Scale = 1 end
        end
        return
    end
    Scale.Scale = UI * 0.96
    tw(Scale, { Scale = UI }, 0.28, Enum.EasingStyle.Quint)
    for _, id in ipairs(parts) do
        local e = els[id]
        if e and e.scale then
            e.scale.Scale = 0.94
            tw(e.scale, { Scale = 1 }, 0.3, Enum.EasingStyle.Quint)
        end
    end
    curtain(true, 0.28)
end

local function closeFx()
    fxToken = fxToken + 1
    local mine = fxToken
    local function hide()
        if mine ~= fxToken or visible then return end
        Root.Visible = false
        local fx = Root:FindFirstChild("OpenFx")
        if fx then fx:Destroy() end
        Root.Rotation = 0
        Scale.Scale = UI
        for _, id in ipairs({ "logo", "tabs", "search", "theme", "rail" }) do
            if els[id] and els[id].scale then els[id].scale.Scale = 1 end
        end
    end
    if not AnimOn then return hide() end
    tw(Scale, { Scale = UI * 0.96 }, 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    curtain(false, 0.16, hide)
end
local function setVisible(v)
    visible = v
    if v then
        openFx()
    else
        closePopup()
        Tip.Visible = false
        closeFx()
    end
    setBlurFn()
end
track(UIS.InputBegan:Connect(function(i, gpe)

    if popup and i.UserInputType == Enum.UserInputType.MouseButton1 then
        local m = mousePos()
        if not pointIn(popup, m) and not (popupBtn and pointIn(popupBtn, m)) then closePopup() end
    end
    if listening then
        if i.UserInputType == Enum.UserInputType.Keyboard then
            if i.KeyCode == Enum.KeyCode.Escape then listening.set("None") else listening.set(i.KeyCode.Name) end
            return
        elseif i.UserInputType == Enum.UserInputType.MouseButton2 or i.UserInputType == Enum.UserInputType.MouseButton3 then
            listening.set(mouseKeyName(i)); return
        end
    end
    if i.UserInputType == Enum.UserInputType.Keyboard and not UIS:GetFocusedTextBox() then
        if i.KeyCode.Name == Values["Settings/Interface/Menu Key"] then
            if Values["Settings/Interface/Menu Key Mode"] == "Hold" then setVisible(true) else setVisible(not visible) end
        end
    end
end))
track(UIS.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Keyboard and Values["Settings/Interface/Menu Key Mode"] == "Hold"
        and i.KeyCode.Name == Values["Settings/Interface/Menu Key"] then setVisible(false) end
end))

local ResizeHint = new("ImageLabel", { AnchorPoint = Vector2.new(47 / 128, 19 / 128), BackgroundTransparency = 1,
    Size = UDim2.fromOffset(32, 32), Visible = false, ZIndex = 90, Image = A.cursor_ew or "" }, Overlay)
local gripShown, cursorHidden = false, false
local function setSystemCursor(hidden)
    if hidden == cursorHidden then return end
    cursorHidden = hidden
    pcall(function() UIS.MouseIconEnabled = not hidden end)
end

local curTip, tipSince = nil, 0
local lastIrid, lastRefl = 0, 0
local hv = { t = 0, n = 0 }   -- what the last hover / tooltip scan saw (mouse, scroll, row list)
track(RunService.Heartbeat:Connect(function()
    if not visible then

        if cursorHidden then setSystemCursor(false); ResizeHint.Visible = false; gripShown = false end
        return
    end
    local now = os.clock()
    if now - (lastIrid or 0) > 1 then   -- only drops records of destroyed strokes: once a second is plenty
        lastIrid = now
        for i = #irid, 1, -1 do
            local r = irid[i]
            if not r.stroke.Parent then table.remove(irid, i)
            end
        end
    end

    if now - (lastRefl or 0) > 0.2 then lastRefl = now; updateReflection() end

    if LogoMark then
        if AnimOn then
            LogoMark.Rotation = 12 * math.sin(now * math.pi * 2 / 6)
            LogoMarkScale.Scale = 1 + 0.04 * math.sin(now * math.pi * 2 / 3)
            local ph = (now % 3) / 1.2
            LogoShine.Offset = Vector2.new(ph <= 1 and (-1 + 2 * ph) or 1, 0)
        else
            LogoMark.Rotation = 0
            LogoMarkScale.Scale = 1
            LogoShine.Offset = Vector2.new(1, 0)
        end
    end
    local m = mousePos()
    local busy = popup or dragState or resizeState or moveState or sliderDrag

    do
        local over = false
        if not busy then
            for _, s in ipairs(els.rail.sides) do
                if s.Visible and pointIn(s, m) then over = true end
            end
        end
        railEdgeHover = over
        local show = over and (A.cursor_ew ~= nil)
        gripShown = over
        setSystemCursor(show)
        ResizeHint.Visible = show
        if show then local p = toGui(m); ResizeHint.Position = UDim2.fromOffset(p.X, p.Y) end
    end
    -- hover + tooltip hit-tests read the position and size of every row / control (dozens per frame on a long tab): they only run
    -- when something could have changed - the mouse moved, the list scrolled or was rebuilt - and a few times a second otherwise
    local cv = Content.CanvasPosition
    local scan = m ~= hv.m or cv ~= hv.c or rowsList ~= hv.rows or #rowsList ~= hv.n or now - hv.t > 0.25
    if scan then hv.m, hv.c, hv.rows, hv.n, hv.t = m, cv, rowsList, #rowsList, now end
    if not busy and scan then
        local inC = pointIn(Content, m)
        for _, r in ipairs(rowsList) do
            local inside = inC and pointIn(r.slot, m)
            if inside ~= r.hover then r.hover = inside; hoverRow(r, inside) end
        end
    end
    local hit = curTip
    if busy or not Values["Settings/Interface/Show Tooltips"] then hit = nil
    elseif scan then
        hit = nil
        for i = #tips, 1, -1 do
            local tp = tips[i]
            if not tp.obj.Parent then table.remove(tips, i)
            elseif tp.obj.AbsoluteSize.X > 0 and pointIn(tp.obj, m) then hit = tp end
        end
    end
    if hit ~= curTip then curTip = hit; tipSince = os.clock(); Tip.Visible = false end
    if hit and os.clock() - tipSince > 0.3 then
        local text = hit.text
        if hit.obj.Parent and hit.obj.Parent.Name == "theme" then text = (hit.text) end
        TipLabel.Text = text
        local p, s = toGui(hit.obj.AbsolutePosition), hit.obj.AbsoluteSize
        local tw_ = (textW(text, 11) + 18) * UI
        local x, y
        if hit.side == "right" then x, y = p.X + s.X + 8, p.Y + s.Y / 2 - 11 * UI
        else x, y = p.X + s.X / 2 - tw_ / 2, p.Y - 28 * UI end
        Tip.Position = UDim2.fromOffset(x, y)
        if not Tip.Visible then

            Tip.Visible = true
            TipScale.Scale = UI * 0.85
            tw(TipScale, { Scale = UI }, 0.2, Enum.EasingStyle.Back)
        end
    end
end))

function setPage(i)
    if i == page and query == "" then return end
    page, tab = i, 1
    query = ""
    local sb = els.search.frame:FindFirstChildOfClass("TextBox")
    if sb and sb.Text ~= "" then sb.Text = "" end
    refreshTabs(true); refreshRail(0.2)
    layout(0.35)
    renderContent()
    if ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
end

function setTab(i)
    if i == tab and query == "" then return end
    tab = i
    for _, b in ipairs(els.tabs.btns) do b.refresh(0.2) end
    els.tabs.moveSlider(0.38)
    do
        local r = els.tabs.btns[tab]
        if els.tabs.sliderScale then tw(els.tabs.sliderScale, { Scale = (r and r.over) and 1.05 or 1 }, 0.18, Enum.EasingStyle.Back) end
    end
    renderContent()
end

function setMode(m, quiet)
    if m ~= "dark" and m ~= "light" then return end
    local changed = (m ~= mode)
    mode = m
    Values["Settings/Interface/Theme"] = (m == "light") and "Light" or "Dark"
    if changed and not quiet and Root.Visible then
        themeWipe(function() applyTheme(0.45) end)
    else
        applyTheme(0.45)
    end
    if not quiet and ENV.EXORA and ENV.EXORA._save then ENV.EXORA._save() end
end

local saveToken = 0
local function save(force)
    if not writefile then return end
    if force ~= true and Values["Settings/Config/Auto Save"] == false then return end
    saveToken = saveToken + 1
    local mine = saveToken
    task.delay(1, function()
        if mine ~= saveToken then return end
        pcall(function()
            if not isfolder("EXORA") then makefolder("EXORA") end
            writefile(CFG_PATH, HttpService:JSONEncode({
                mode = mode, zones = Z, w = W, h = H, x = winTL.X, y = winTL.Y, values = Values, page = page,
                railOpen = els.rail and els.rail.expanded or false,
            }))
        end)
    end)
end

-- ===== config profiles: Settings > Profiles =====
-- Named snapshots (all settings, theme, optionally the menu layout) kept as EXORA/configs/<name>.json,
-- plus copy / paste through the clipboard so a setup can be shared as plain text.
;(function()
    local DIR = "EXORA/configs"
    local SELF = { ["Settings/Profiles/Config Name"] = true, ["Settings/Profiles/Saved Configs"] = true, ["Settings/Profiles/Load Layout With Config"] = true }
    local specByKey = {}
    for _, s in ipairs(FLAT) do specByKey[s.key] = s end

    local function say(msg)
        local F = ENV.EXORA and ENV.EXORA._f
        if F and F.toast then pcall(F.toast, nil, msg) end
    end
    local function safe(n)
        n = tostring(n or ""):gsub("[^%w%-%_ ]", "")
        n = n:gsub("^%s+", ""):gsub("%s+$", "")
        return n:sub(1, 24)
    end
    local function ready() return writefile and readfile and isfile and makefolder and isfolder and true or false end
    local function path(n) return DIR .. "/" .. n .. ".json" end
    local function ensure()
        if not isfolder("EXORA") then makefolder("EXORA") end
        if not isfolder(DIR) then makefolder(DIR) end
    end
    local function select(n) Values["Settings/Profiles/Saved Configs"] = n or "None" end

    function CFG.list()
        local out = {}
        pcall(function()
            if listfiles and isfolder and isfolder(DIR) then
                for _, p in ipairs(listfiles(DIR)) do
                    local n = tostring(p):match("([^/\\]+)%.json$")
                    if n then out[#out + 1] = n end
                end
            end
        end)
        table.sort(out, function(a, b) return a:lower() < b:lower() end)
        if #out == 0 then out[1] = "None" end
        return out
    end

    local function snapshot()
        local vals = {}
        for k, v in pairs(Values) do if not SELF[k] then vals[k] = v end end
        return { v = 1, mode = mode, zones = Z, w = W, h = H, values = vals }
    end

    local function apply(cfg, withLayout)
        if type(cfg) ~= "table" or type(cfg.values) ~= "table" then return false end
        local changed = {}
        for k, v in pairs(cfg.values) do
            local skip = SELF[k] or (not withLayout and k:sub(1, 12) == "Overlay/Pos/")
            if not skip and Values[k] ~= nil and type(v) == type(Values[k]) and Values[k] ~= v then
                Values[k] = v
                if specByKey[k] then changed[#changed + 1] = specByKey[k] end
            end
        end
        for _, s in ipairs(changed) do
            if s.key ~= "Settings/Interface/Theme" then fire(s) end   -- callbacks / listeners (scale, speed, blur, ...)
        end
        if withLayout then
            if type(cfg.zones) == "table" then for k, v in pairs(cfg.zones) do if Z[k] ~= nil and type(v) == "string" then Z[k] = v end end end
            if type(cfg.w) == "number" and type(cfg.h) == "number" then
                W, H = clamp(cfg.w, 470, 1100), clamp(cfg.h, 280, 760)
                tw(Root, { Size = UDim2.fromOffset(W, H) }, 0.4)
            end
            layout(0.5)
        end
        if cfg.mode == "light" or cfg.mode == "dark" then setMode(cfg.mode, true) end
        if syncDeps then syncDeps() end
        renderContent(true)
        save(true)
        return true
    end

    function CFG.save()
        if not ready() then return say("Config files are not supported by this executor") end
        local n = safe(Values["Settings/Profiles/Config Name"])
        if n == "" then n = safe(Values["Settings/Profiles/Saved Configs"]); if n == "None" then n = "" end end
        if n == "" then return say("Type a config name first") end
        local existed = isfile(path(n))
        local ok, err = pcall(function() ensure(); writefile(path(n), HttpService:JSONEncode(snapshot())) end)
        if not ok then return say("Could not save: " .. tostring(err):sub(1, 40)) end
        Values["Settings/Profiles/Config Name"] = n
        select(n)
        renderContent(true)
        say((existed and "Config updated: " or "Config saved: ") .. n)
    end

    function CFG.load()
        if not ready() then return say("Config files are not supported by this executor") end
        local n = Values["Settings/Profiles/Saved Configs"]
        if not n or n == "None" or not isfile(path(n)) then return say("Pick a saved config first") end
        local ok, cfg = pcall(function() return HttpService:JSONDecode(readfile(path(n))) end)
        if not ok or not apply(cfg, Values["Settings/Profiles/Load Layout With Config"] ~= false) then return say("Config is damaged: " .. n) end
        say("Config loaded: " .. n)
    end

    function CFG.delete()
        local n = Values["Settings/Profiles/Saved Configs"]
        if not delfile or not n or n == "None" or not isfile(path(n)) then return say("Pick a saved config first") end
        pcall(delfile, path(n))
        local rest = CFG.list()
        select(rest[1])
        renderContent(true)
        say("Config deleted: " .. n)
    end

    function CFG.copy()
        local ok = pcall(function() setclipboard(HttpService:JSONEncode(snapshot())) end)
        say(ok and "Config copied to clipboard" or "Clipboard is not supported by this executor")
    end

    -- import: the text field (Ctrl+V into it, Enter) or, when the executor can read the clipboard, CFG.paste()
    function CFG.import(txt)
        if type(txt) ~= "string" or txt:gsub("%s", "") == "" then return say("Paste the config text first") end
        local ok, cfg = pcall(function() return HttpService:JSONDecode(txt) end)
        if not ok or not apply(cfg, Values["Settings/Profiles/Load Layout With Config"] ~= false) then return say("That text is not a valid config") end
        say("Config imported")
    end
    function CFG.paste()
        local txt
        pcall(function() txt = getclipboard and getclipboard() end)
        CFG.import(txt)
    end

    local resetAt = 0
    function CFG.reset()
        if os.clock() - resetAt > 4 then resetAt = os.clock(); return say("Press Reset All Settings again to confirm") end
        resetAt = 0
        local vals = {}
        for _, s in ipairs(FLAT) do
            if not SELF[s.key] and s.t ~= "button" and s.t ~= "label" then
                vals[s.key] = s.d
                if s.mode then vals[(s.key:gsub("[^/]+$", s.mode.key))] = s.mode.def end
            end
        end
        apply({ values = vals, mode = "dark" }, false)
        say("All settings reset to defaults")
    end
end)()

function resetLayoutFn()
    for k, v in pairs(DEFAULT_ZONES) do Z[k] = v end
    W, H = 500, 320
    local vp = workspace.CurrentCamera.ViewportSize
    winTL = Vector2.new(math.floor((vp.X - W * UI) / 2), math.floor((vp.Y - H * UI) / 2))
    tw(Root, { Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(winTL.X + W * UI / 2, winTL.Y + H * UI / 2) }, 0.5)
    layout(0.5)
    save()
end

function unloadFn()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() UIS.MouseIconEnabled = true end)
    pcall(function() ENV.EXORA_OV.gui:Destroy() end)
    ENV.EXORA_OV = nil
    pcall(function() blur:Destroy() end)
    pcall(function() gui:Destroy() end)
    for _, c in pairs(CONTRIB.tpl) do pcall(function() c.m:Destroy() end) end   -- the remembered owner avatars
    CONTRIB.tpl = {}
    for _, m in pairs(CONTRIB.parked or {}) do pcall(function() m:Destroy() end) end
    CONTRIB.parked = {}
    ENV.EXORA, ENV.EXORA_UNLOAD = nil, nil
end

ENV.EXORA_UNLOAD = unloadFn
ENV.EXORA = {
    Values = Values,
    STATUS = STATUS,
    _save = save,
    Config = CFG,   -- Config.save / load / delete / copy / paste / reset / list
    Save = function() save(true) end,
    SetTheme = function(m) setMode(m) end,
    SetScale = function(v)
        local grew = clamp(v / 100, 0.7, 2) > UI + 0.001
        UI = clamp(v / 100, 0.7, 2)
        if grew and winTL then   -- a bigger menu must not end up mostly off-screen: pull it back in (top-left wins when it cannot fit)
            local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
            winTL = Vector2.new(math.max(math.min(winTL.X, vp.X - W * UI - 8), 8), math.max(math.min(winTL.Y, vp.Y - H * UI - 8), 8))
        end
        TipScale.Scale = UI; tw(Scale, { Scale = UI }, 0.2); applyWindow(); task.defer(relayoutColumns)
    end,
    Toggle = function() setVisible(not visible) end,
    IsVisible = function() return visible end,
    _setWin = function(x, y) winTL = Vector2.new(x, y); applyWindow() end,   -- test hook: put the menu somewhere (same path as dragging it)
    -- menu rectangle + current page/tab + how far the floating rail sticks out on each side (left, right, top, bottom, in px),
    -- so windows docked to the menu never sit on top of it
    Win = function()
        local r = els and els.rail
        local pl, pr, pt, pb = 0, 0, 0, 0
        if r and r.x and r.w then
            if r.x < 0 then pl = (-r.x + 8) * UI end
            if r.x + r.w > W then pr = (r.x + r.w - W + 8) * UI end
            if r.y < 0 then pt = (-r.y + 8) * UI end
            if r.y + r.h > H then pb = (r.y + r.h - H + 8) * UI end
        end
        return winTL.X, winTL.Y, W * UI, H * UI, page, tab, visible, pl, pr, pt, pb
    end,
    Get = function(key) return Values[key] end,

    OnChanged = function(key, fn) Listeners[key] = Listeners[key] or {}; table.insert(Listeners[key], fn) end,
    Unload = unloadFn,
    _go = function(p, t) if p then setPage(p) end; if t then setTab(t) end end,   -- test hook: open page p / tab t (indexes)
    _pages = PAGES,   -- test hook: the merged page tree (read-only)
}

-- ===================== the game script's features =====================
-- def.features(ctx) is called once, right before the menu is shown: the game logic (aimbot, ESP, movement, ...) lives in the game
-- script and reaches the menu through ctx (values, theme, widgets) and through ENV.EXORA / ENV.EXORA_OV.
local ctx = {
    Values = Values, track = track, A = A, new = new, tw = tw, clamp = clamp, round = round, setFont = setFont, corner = corner,
    THEMES = THEMES, reg = reg, STATUS = STATUS, PAGES = PAGES, FLAT = FLAT, gui = gui, Root = Root, Scale = Scale,
    icon = icon, setMode = setMode, pill = pill, tabPill = tabPill, place = place, blur = blur,
    -- things that change while the menu lives are read through these
    getUI = function() return UI end, getWinTL = function() return winTL end, getW = function() return W end, getH = function() return H end,
    getMode = function() return mode end, getAnimOn = function() return AnimOn end,
}
if def.features then
    local ok, e = pcall(def.features, ctx)
    if not ok then warn("EXORA features: " .. tostring(e)); LOG("Game features failed: " .. tostring(e), "err") end
end

-- ===================== overlays shown in EVERY game: watermark + keybinds window (overlays.lua) =====================
-- fetched like the game scripts (local base first, the official one as a fallback); a failure only costs these two windows
do
    local src
    for _, base in ipairs({ BASE, OFFICIAL }) do
        local ok, d = pcall(game.HttpGet, game, base .. "overlays.lua?t=" .. os.time())
        if ok and type(d) == "string" and #d > 200 and not d:find("^%s*404") then src = d break end
        if base == OFFICIAL then break end
    end
    local okRun, err = false, "overlays.lua not found"
    if src then
        local fn, perr = loadstring(src)
        if fn then
            local okF, setup = pcall(fn)
            if okF and type(setup) == "function" then okRun, err = pcall(setup, ctx) else err = okF and "bad module" or setup end
        else err = perr end
    end
    if not okRun then warn("EXORA overlays: " .. tostring(err)); LOG("Overlays failed: " .. tostring(err), "err") end
end

applyTheme(0)
refreshRail(0)
layout(0)
renderContent()
setBlurFn()
LOG("Interface ready", "ok", 98)
if loader then pcall(loader.Finish, loader) end   -- waits for the loader's minimum time, then closes it
gui.Enabled = true
openFx(true)
end

return {
    Loader = Loader, Start = Start, BASE = BASE,
    -- row constructors and helpers for the game script's menu pages
    T = T, S = S, D = D, K = K, B = B, KM = KM, COLN = COLN, COLORS = COLORS, hexOf = hexOf, colorFrom = colorFrom,
    ACT_MODES = ACT_MODES, ACT_DESC = ACT_DESC, TOG_DESC = TOG_DESC,
}
