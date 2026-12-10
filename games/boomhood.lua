--==============================================================================
-- EXORA game script: Boom Hood (Da Hood-like)
--   Started by loader.lua when the place / a characteristic part matches. It pulls the UI library (main.lua) with loadstring, describes
--   the menu (pages / rows / dependencies), brings the game logic (aimbot, triggerbot, silent aim, radar, ESP, movement, exploits, ...)
--   and hands all of it to EXORA.Start.
--==============================================================================
local ENV = (getgenv and getgenv()) or _G
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()   -- ?t= skips the CDN cache
local T, S, D, K, B, KM = EXORA.T, EXORA.S, EXORA.D, EXORA.K, EXORA.B, EXORA.KM
local COLN, COLORS, colorFrom = EXORA.COLN, EXORA.COLORS, EXORA.colorFrom
local ACT_MODES, ACT_DESC, TOG_DESC = EXORA.ACT_MODES, EXORA.ACT_DESC, EXORA.TOG_DESC

local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local RunService   = game:GetService("RunService")
local Lighting     = game:GetService("Lighting")
local HttpService  = game:GetService("HttpService")
local TextService  = game:GetService("TextService")
local CoreGui      = game:GetService("CoreGui")

-- ---------------------------------------------------------------- menu rows

-- ESP rows: every element has a neutral / enemy / friendly colour
local function C3(n, d) return { D(n .. " Color", d, COLN), D("Enemy " .. n .. " Color", d, COLN), D("Friendly " .. n .. " Color", d, COLN) } end
local function cat(...) local r = {}; for _, t in ipairs({ ... }) do for _, x in ipairs(t) do r[#r + 1] = x end end return r end

-- A row is saved under "<page id>/<tab id>/<label>" (the library's rule). keyed("Old/Tab/", rows) gives every row of the list that saved key
-- explicitly: a row can then be shown in whatever tab fits it best and still keep what the user saved (and what the code reads).
local function keyed(prefix, rows)
    for _, r in ipairs(rows) do if not r.key then r.key = prefix .. r.l end end
    return rows
end

-- the "how it is switched on" column every feature tab has: key + mode, popup details, second (latch) key
local function profileCol(prefix)
    local rows = {
        D("Profile Mode", "Default", { "Default", "Legacy", "Adaptive", "Custom" }),
        KM("Activation Key", "Mouse 4", "Key Mode", ACT_MODES, "Hold", ACT_DESC),
        T("Target Highlight", true),
        S("Profile Strength", 50, 0, 100, "%"),
        S("Transition Delay", 100, 0, 500, " ms"),
        D("Response Policy", "Balanced", { "Balanced", "Fast", "Smooth", "Strict" }),
        T("Show Profile Changes", true),
        S("Indicator Opacity", 50, 0, 100, "%"),
        S("Indicator Duration", 250, 0, 1000, " ms"),
        KM("Secondary Key", "None", "Secondary Mode", { "Toggle", "Hold", "Always" }, "Toggle",
            { Toggle = "press to latch on / off", Hold = "latched while the key is held", Always = "always latched" }),
        T("Keep Last Mode", true),
    }
    return prefix and keyed(prefix, rows) or rows
end

-- ---------------------------------------------------------------- pages
-- Layout (who / what / where):
--   Combat     the three ways of hitting a player: Aimbot, Triggerbot, Silent Aim
--   Targeting  WHO those three go for: how a target is chosen (Selection), who may be one (Filters), your friend / enemy list (Players),
--              and when targeting works at all (Behavior)
--   Visuals    everything you see: Players (ESP), Radar, Effects (hits / bullets), Local (your character), World, Screen
--   Movement   Character (speed, fly, noclip, teleport) and Assist (jump / strafe help)
--   Utility    automation and small helpers
--   Settings   menu, config, profiles, overlay windows, keybind handling
-- Page / tab `id` and row `key` are the old names: they keep what the user saved.
local PAGES = {
    { name = "Combat", id = "Home", icon = "gamepad", tabs = {
        { name = "Aimbot", left = {
            T("Enable Aimbot", true), D("Target Mode", "Mouse", { "Mouse", "Camera" }),
            S("Maximum Distance", 250, 0, 1000), S("Limit Distance", 70, 0, 100),
            T("Smooth Transitions", true), S("Response Speed", 35, 0, 100), T("Ease Near Target", true), T("Adaptive Response", false), T("Follow Movement", false),
            T("Ignore While Reloading", false), T("Release On Manual Input", true),
        }, right = profileCol() },
        { name = "Triggerbot", left = {
            T("Enable Triggerbot", false),
            T("Must See Target", true), T("Wall Check", true), T("Forcefield Check", true), T("Ignore Teammates", true),
            T("Only When Aiming", false), T("Gun Check", true), T("Knife Check", true),
            S("Reaction Speed", 25, 0, 100, "%"), T("Wait For Steady Aim", true), T("Slow First Shot", true), T("Keep Shooting After Miss", false),
            T("Speed Up Over Time", true), S("Speed Up Amount", 45, 0, 100), T("Pause On Fast Mouse", false),
        }, right = profileCol() },
        { name = "Silent Aim", left = {
            T("Enable Silent Aim", false), D("Hit Part", "Head", { "Head", "Torso", "Closest" }), S("Hit Chance", 100, 0, 100, "%"),
            S("Silent FOV", 160, 20, 700, " px"), T("Show FOV Circle", true),
            T("Wall Check", true), S("Maximum Distance", 300, 0, 1000), T("Ignore While Reloading", true),
        }, right = profileCol() },
    } },
    { name = "Targeting", id = "Targeting", icon = "crosshair", tabs = {
        -- how a target is chosen (used by Aimbot, Triggerbot and Silent Aim)
        { name = "Selection", id = "Priority", left = cat(
            keyed("Home/Targeting/", { D("Target Priority", "Automatic", { "Automatic", "Nearest", "Lowest Health", "Crosshair" }) }),
            { D("Primary Part", "Head", { "Head", "Torso", "Nearest Part" }) },
            keyed("Home/Targeting/", { T("Prefer Nearest", true) }),
            { T("Prefer Low Health", false), T("Prefer Closest To Cursor", true), D("Sort Mode", "Distance", { "Distance", "Health", "Angle" }), S("Max Targets", 3, 1, 10) }
        ), right = cat(
            keyed("Home/Targeting/", { S("Detection Radius", 45, 0, 100) }),
            { S("Field Of View", 90, 10, 360, "°") },
            keyed("Home/Targeting/", { T("Keep Current Target", true), S("Minimum Hold Time", 20, 0, 100, " ms") }),
            { T("Sticky Lock", false), S("Lock Strength", 60, 0, 100, "%"), K("Switch Target Key", "Q") }
        ) },
        -- who may be a target at all
        { name = "Filters", id = "Filters", left = cat(
            { T("Players", true), T("NPCs", false), T("Dead Targets", false), S("Min Health", 0, 0, 100, "%"), S("Max Health", 100, 0, 100, "%"),
              T("Ignore Forcefield", true) },
            keyed("Targeting/Priority/", { T("Ignore Invisible", false) })
        ), right = cat(
            keyed("Targeting/Priority/", { T("Wall Check", true), T("Ignore Friends", true) }),
            keyed("Targeting/Players/", { T("Target Friendly", false), T("Target Neutral", true), T("Target Enemy", true) }),
            { T("Whitelist Enabled", false), T("Blacklist Enabled", false) }
        ) },
        -- your own friend / neutral / enemy list and the rules that fill it
        { name = "Players", id = "Players", left = {
            { t = "players", l = "Players", h = 250 },
        }, right = {
            T("Friends Are Friendly", true), T("Teams Set Status", true),
            B("Reset Statuses", "Reset", function() ENV.EXORA.STATUS.reset() end),
        } },
        -- when targeting works at all (and the key that switches it)
        { name = "Behavior", id = "Behavior", left = cat(
            keyed("Home/Targeting/", { T("Pause In Menus", false), T("Block While Typing", false), T("Only While Aiming", false), T("Require Valid Target", false) }),
            keyed("Targeting/Filters/", { S("Scan Rate", 60, 10, 240, " hz") })
        ), right = profileCol("Home/Targeting/") },
    } },
    { name = "Visuals", id = "Visuals", icon = "radar", tabs = {
        { name = "Players", left = cat(
            { T("ESP Enabled", false), T("Show Friendly", true), T("Show Neutral", true), T("Show Enemy", true), S("Max Distance", 0, 0, 2000, " st"), S("3D Players Limit", 12, 3, 30) },
            { T("Box", false), D("Box Outline Color", "Dark", COLN) }, C3("Box", "White"),
            { T("Name", false), T("Use Display Name", false) }, C3("Name", "White"),
            { T("Image", false), D("Image Style", "glow", { "gradient fill", "fill", "glow" }), S("Image Opacity", 15, 0, 100, "%") }, C3("Image", "White"),
            { T("Health Bar", false), T("Health Gradient", false), D("Health Gradient Color", "Ice", COLN), D("Health Outline Color", "Dark", COLN) }, C3("Health", "Lime"),
            { T("Health Text", false), T("Hide Text If Full", false) }, C3("Health Text", "White"),
            { T("Armor Bar", false), T("Hide If No Armor", false), T("Armor Gradient", false), D("Armor Gradient Color", "Ice", COLN), D("Armor Outline Color", "Dark", COLN) }, C3("Armor", "Sky")
        ), right = cat(
            { T("Tool Text", false), D("Text Case", "lowercase", { "lowercase", "uppercase" }) }, C3("Tool Text", "White"),
            { T("Tool Icon", false) }, C3("Tool Icon", "White"),
            { T("Highlight", false), T("Highlight Behind Walls", true) }, C3("Highlight Fill", "Black"), C3("Highlight Outline", "White"),
            { T("Material", false), D("Material Type", "neon", { "neon", "forcefield" }), S("Material Opacity", 80, 0, 100, "%") }, C3("Material", "Lavender"),
            { D("Main Font", "Plex", { "UI", "System", "Plex", "Monospace" }), D("Small Font", "Plex", { "UI", "System", "Plex", "Monospace" }) }
        ) },
        { name = "Radar", left = {
            T("Active Indicator", true), T("Target Indicator", true), T("Bind Hint", false),
            S("Indicator Size", 50, 0, 100, "%"), S("Indicator Opacity", 70, 0, 100, "%"),
            T("Show Map", true), S("Radar Range", 250, 80, 600, " st"), S("Map Tilt", 55, 25, 85, "°"),
        }, right = profileCol() },
        { name = "Effects", left = {
            T("Bullet Tracers", false), D("Tracer Style", "laser", { "laser", "light", "flow", "line" }), D("Tracer Color", "Cyan", COLN),
            D("Tracer End Color", "Pink", COLN), S("Tracer Time", 800, 100, 1500, " ms"),
            T("Bullet Impacts", false), D("Impact Style", "sphere", { "sphere", "cube" }), D("Impact Color", "Cyan", COLN),
            D("Impact Animation", "pop", { "pop", "fade", "none" }), S("Impact Time", 800, 100, 1500, " ms"),
            T("Hit Notifications", false),
        }, right = {
            T("Hit Marker 2D", false), T("Hit Marker 3D", false), T("Damage Numbers", false), T("Hit Skeleton", false),
            T("Hit Particles", false), D("Particle Type", "sparks", { "sparks", "bubble", "orbs", "air" }),
            T("Hit Overlay", false), T("Hit Chams", false),
            T("Hit Sound", false), D("Hit Sound Type", "ping", { "ping", "click", "bass", "button" }), S("Hit Volume", 100, 0, 500, "%"),
            D("Hit Color", "Cyan", COLN), D("Kill Color", "Red", COLN), S("Hit Effect Time", 800, 100, 2000, " ms"),
        } },
        -- your own character
        { name = "Local", left = {
            T("Show Arms In First Person", false),
            T("Character Highlight", false), D("Local Highlight Color", "Black", COLN), D("Local Outline Color", "White", COLN),
            T("Character Material", false), D("Local Material Type", "neon", { "neon", "forcefield" }), D("Local Material Color", "Lavender", COLN),
            T("Material Tools", false), D("Tools Material Type", "neon", { "neon", "forcefield" }), D("Tools Material Color", "Lavender", COLN),
        }, right = {
            T("Animated Tools", false), S("Tool Horizontal", 20, 0, 100, "%"), S("Tool Horizontal Speed", 30, 1, 100, "%"),
            S("Tool Vertical", 20, 0, 100, "%"), S("Tool Vertical Speed", 30, 1, 100, "%"),
            T("Particle Aura", false), D("Aura Color", "Lavender", COLN), D("Aura Type", "sparkles", { "sparkles", "smoke", "orbs" }),
            T("Hide Player Nametags", false),
        } },
        -- the world around you: time, sky, weather, sound
        { name = "World", id = "World", left = cat(
            keyed("Visuals/Lighting/", {
                T("World Time", false), S("Time Of Day", 14, 0, 24, " h"),
                T("Atmosphere", false), D("Atmosphere Color", "White", COLN), D("Atmosphere Decay", "Gray", COLN),
                S("Haze", 10, 0, 100, "%"), S("Glare", 100, 0, 100, "%"), S("Offset", 0, 0, 100, "%"), S("Density", 35, 0, 100, "%"),
                T("Ambient", false), D("Ambient Color", "Gray", COLN), D("Outdoor Color", "Gray", COLN),
            }),
            keyed("Exploits/Misc/", { T("No Fog", false) })
        ), right = {
            T("Weather", false), D("Weather Type", "rain", { "light rain", "rain", "snow" }), D("Weather Color", "White", COLN), S("Weather Rate", 100, 1, 100, "%"),
            T("Background Noise", false), D("Noise Sound", "night", { "windy winter", "thunderstorm", "light rain", "night", "day" }), S("Noise Volume", 25, 0, 100, "%"),
        } },
        -- what happens to the picture itself: colour grading, camera, crosshair
        { name = "Screen", id = "Lighting", left = cat(
            keyed("Visuals/Lighting/", {
                T("Saturation", false), S("Saturation Amount", 10, -100, 100, "%"),
                T("Contrast", false), S("Contrast Amount", 5, -100, 100, "%"),
                T("Color Tint", false), D("Tint Color", "White", COLN),
            }),
            keyed("Visuals/World/", { T("Motion Blur", false), S("Blur Amount", 40, 0, 100, "%") }),
            keyed("Exploits/Misc/", { S("Field Of View", 70, 30, 120, "°"), T("Infinite Zoom", false) }),
            keyed("Visuals/Lighting/", { T("Aspect Ratio", false), S("Aspect Value", 80, 10, 120, "%") })
        ), right = cat(
            keyed("Visuals/Lighting/", {
                T("Custom Crosshair", false), D("Crosshair Color", "White", COLN), S("Crosshair Size", 8, 2, 40, " px"),
                S("Crosshair Gap", 4, 0, 20, " px"), S("Crosshair Thickness", 2, 1, 6, " px"),
                T("Crosshair Spin", false), S("Spin Speed", 15, 1, 100, "%"),
            }),
            keyed("Visuals/World/", { T("Disable Rendering", false), T("Force Chat Visible", false) })
        ) },
    } },
    { name = "Movement", id = "Controls", icon = "scan", tabs = {
        { name = "Character", id = "Character", left = keyed("Exploits/Misc/", {
            S("Walk Speed", 16, 8, 120), S("Jump Power", 50, 20, 200), T("Click Teleport", false),
        }), right = keyed("Exploits/Misc/", {
            T("Fly", false), S("Fly Speed", 50, 10, 200), KM("Fly Key", "F", "Fly Key Mode", ACT_MODES, "Toggle", { Toggle = "press to pause / resume", Hold = "flies only while held", Always = "key ignored, always on" }),
            T("Noclip", false), KM("Noclip Key", "V", "Noclip Key Mode", ACT_MODES, "Toggle", { Toggle = "press to pause / resume", Hold = "noclip only while held", Always = "key ignored, always on" }),
        }) },
        { name = "Assist", id = "Movement", left = {
            T("Jump Assistance", true), T("Strafe Assistance", false), T("Keep Direction", false),
            T("Respect Manual Input", true), S("Assist Strength", 35, 0, 100), T("Smooth Start", false),
            T("Smooth Stop", false), T("Adaptive Intervals", false), T("Sync With Input", false),
        }, right = profileCol() },
    } },
    { name = "Utility", id = "Exploits", icon = "rocket", tabs = {
        { name = "Automation", left = {
            T("Auto Collect", false), T("Auto Interact", false), S("Interact Range", 12, 2, 40, " st"),
        }, right = keyed("Exploits/Misc/", {
            T("Anti AFK", true), T("Fast Respawn", false),
        }) },
        { name = "Server", id = "Server", left = keyed("Exploits/Automation/", {
            T("Auto Rejoin", false), D("Server Hop", "Disabled", { "Disabled", "Least Players", "Random" }), S("Hop Delay", 30, 5, 120, " s"),
        }), right = keyed("Exploits/Automation/", {
            B("Rejoin Now", "Rejoin", function() pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId) end) end),
        }) },
    } },
    -- tabs added to the library's own Settings page (menu / config / profiles): the overlay windows and the keybind handling
    { name = "Settings", tabs = {
        -- (the Watermark + Keybinds switches live in the library's own Overlay tab now: they exist in every game; these rows are appended to it)
        { name = "Overlay", left = {}, right = {
            T("Show ESP Preview", true), D("Preview Mode", "3D", { "2D", "3D" }), D("Preview Dock", "Right", { "Right", "Left", "Free" }),
            T("Preview Emote", false), T("Preview Spin", true),
        } },
        { name = "Keybinds", id = "Bindings", left = keyed("Controls/Bindings/", {
            T("Allow Global Binds", true), T("Require Modifier", false), T("Prevent Conflicts", true),
            T("Ignore Repeated Input", true), S("Repeat Delay", 250, 0, 500, " ms"), T("Remember Profile", false),
            T("Restore Last Bind", false), T("Confirm Profile Change", false), T("Keep Shared Binds", true),
        }), right = profileCol("Controls/Bindings/") },
    } },
}

-- ---------------------------------------------------------------- plain-words names shown for rows
local SIMPLE = {
    -- shared "profile" column
    ["Profile Mode"] = "Mode", ["Activation Key"] = "Key", ["Target Highlight"] = "Highlight Target", ["Profile Strength"] = "Strength",
    ["Transition Delay"] = "Start Delay", ["Response Policy"] = "Style", ["Show Profile Changes"] = "Show Mode Change",
    ["Indicator Opacity"] = "Popup Opacity", ["Indicator Duration"] = "Popup Time", ["Secondary Key"] = "Second Key", ["Keep Last Mode"] = "Remember Mode",
    -- Home / Aimbot
    ["Enable Aimbot"] = "Aimbot On", ["Visible Targets"] = "Only Visible Targets", ["Smooth Transitions"] = "Smooth Aim",
    ["Follow Movement"] = "Follow Target Move", ["Ease Near Target"] = "Slow Near Target", ["Adaptive Response"] = "Auto Speed",
    ["Response Speed"] = "Aim Speed", ["Limit Distance"] = "Distance Limit", ["Respect Visibility"] = "Skip Hidden Targets",
    ["Ignore While Reloading"] = "Off While Reloading", ["Release On Manual Input"] = "Stop If I Move Mouse", ["Maximum Distance"] = "Max Distance",
    -- Home / Triggerbot
    ["Home/Triggerbot/Keep Shooting After Miss"] = "Shoot After Miss", ["Enable Triggerbot"] = "Triggerbot On",
    -- Home / Silent Aim
    ["Enable Silent Aim"] = "Silent Aim On", ["Hit Part"] = "Body Part", ["Silent FOV"] = "Aim Circle Size", ["Show FOV Circle"] = "Show Circle",
    -- Home / Targeting
    ["Prefer Nearest"] = "Pick Closest", ["Detection Radius"] = "Search Size", ["Target Priority"] = "Who To Pick", ["Keep Current Target"] = "Stay On Target",
    ["Require Valid Target"] = "Only With Target", ["Block While Typing"] = "Off While Typing", ["Pause In Menus"] = "Off In Menu",
    ["Minimum Hold Time"] = "Min Hold Time",
    -- Targeting
    ["Primary Part"] = "Aim At", ["Prefer Low Health"] = "Pick Low Health", ["Prefer Closest To Cursor"] = "Pick Closest To Cursor",
    ["Targeting/Priority/Field Of View"] = "Circle Size", ["Sticky Lock"] = "Stay Locked", ["Lock Strength"] = "Lock Power",
    ["Ignore Invisible"] = "Ignore Invisible Players", ["Sort Mode"] = "Sort By",
    ["Dead Targets"] = "Dead Players", ["Whitelist Enabled"] = "Use Whitelist", ["Blacklist Enabled"] = "Use Blacklist",
    ["Team Filter"] = "Which Team", ["Ignore Forcefield"] = "Skip Forcefield", ["Scan Rate"] = "Update Rate",
    -- Controls
    ["Jump Assistance"] = "Auto Jump", ["Strafe Assistance"] = "Air Strafe Help", ["Keep Direction"] = "Keep Walking",
    ["Respect Manual Input"] = "My Keys Win", ["Assist Strength"] = "Help Strength", ["Smooth Start"] = "Slow Start", ["Smooth Stop"] = "Slow Stop",
    ["Adaptive Intervals"] = "Save Performance", ["Sync With Input"] = "Match Input Timing",
    ["Allow Global Binds"] = "Keys Work Over UI", ["Require Modifier"] = "Need Alt Held", ["Prevent Conflicts"] = "Block Same Keys",
    ["Ignore Repeated Input"] = "Ignore Fast Repeat", ["Repeat Delay"] = "Repeat Wait", ["Remember Profile"] = "Remember Mode",
    ["Restore Last Bind"] = "Restore Last Key", ["Confirm Profile Change"] = "Confirm Mode Change", ["Keep Shared Binds"] = "Allow Same Key",
    -- Visuals
    ["Bounding Boxes"] = "Boxes", ["Skeleton Lines"] = "Skeleton", ["Directional Arrows"] = "Arrows", ["Occlusion Indicator"] = "Behind Wall Marker",
    ["Maximum Range"] = "Max Range", ["Distance Label"] = "Distance", ["Equipment Label"] = "Held Item", ["Status Label"] = "Status",
    ["Label Spacing"] = "Text Spacing", ["Visible Check"] = "Color By Visibility", ["Visible Palette"] = "Visible Colors", ["Profile Picture"] = "Avatar",
    ["Self ESP"] = "Show Myself", ["Friend Check"] = "Mark Friends", ["Text Font"] = "Font", ["Gradient Text"] = "Color Fade Text",
    ["Text Animation"] = "Text Effect", ["Text Speed"] = "Effect Speed", ["Footstep Circles"] = "Step Rings",
    ["Box Overlay"] = "Boxes", ["Name Tags"] = "Names", ["Distance Labels"] = "Distances", ["Tracers"] = "Lines To Players",
    ["Overlay Opacity"] = "Visibility",
    ["Active Indicator"] = "Show Active Feature", ["Target Indicator"] = "Show Target", ["Bind Hint"] = "Show Key Hint",
    ["Indicator Size"] = "Icon Size", ["Visuals/Radar/Indicator Opacity"] = "Icon Opacity",
    -- Exploits
    ["Infinite Zoom"] = "Unlimited Zoom", ["Exploits/Misc/Field Of View"] = "Camera FOV", ["Click Teleport"] = "Teleport To Click",
    ["Auto Interact"] = "Auto Use", ["Interact Range"] = "Use Range",
    -- Settings (overlay windows)
    ["Preview Dock"] = "Preview Position",
}

-- positions of the movable overlay windows ("x,y" strings; empty = default place) - must exist before the config is loaded
local DEFAULTS = {}
for _, k in ipairs({ "Radar", "Preview" }) do DEFAULTS["Overlay/Pos/" .. k] = "" end   -- (Keybinds / Watermark positions are defaulted by the library)
DEFAULTS["Overlay/EmoteId"] = ""   -- last emote / animation id typed into the preview

-- ---------------------------------------------------------------- rows that only show while their master toggle is on
local function deps(h)
    local on, isnt, all, any, tabOf, dep, PAGES, Values = h.on, h.isnt, h.all, h.any, h.tabOf, h.dep, h.PAGES, h.Values

    -- the profile column of every feature tab: the toast details only matter while "Show Profile Changes" is on
    for _, pg in ipairs(PAGES) do
        for _, tb in ipairs(pg.tabs) do
            if tb.right[1] and tb.right[1].l == "Profile Mode" then
                local base = (tb.right[1].key:gsub("[^/]+$", ""))   -- the column's saved-key prefix (it may differ from where the tab is shown)
                local fn = on(base .. "Show Profile Changes")
                for _, s in ipairs(tb.right) do
                    if s.l == "Indicator Opacity" or s.l == "Indicator Duration" then s.dep = s.dep and all(s.dep, fn) or fn end
                end
            end
        end
    end

    -- Home / Aimbot: "Enable Aimbot" is the master of the whole tab
    local A = "Home/Aimbot/"
    dep("Home", "Aimbot", "left", "Response Speed", on(A .. "Smooth Transitions"))
    dep("Home", "Aimbot", "left", "Limit Distance", function() return Values[A .. "Target Mode"] == "Camera" end)   -- the screen limit only exists in Camera mode
    local ab = tabOf("Home", "Aimbot")
    for _, side in ipairs({ "left", "right" }) do
        for _, s in ipairs(ab[side]) do
            if s.l ~= "Enable Aimbot" then s.dep = s.dep and all(on(A .. "Enable Aimbot"), s.dep) or on(A .. "Enable Aimbot") end
        end
    end

    -- Home / Silent Aim: "Enable Silent Aim" is the master of the whole tab
    local SA = "Home/Silent Aim/"
    local sa = tabOf("Home", "Silent Aim")
    for _, side in ipairs({ "left", "right" }) do
        for _, s in ipairs(sa[side]) do
            if s.l ~= "Enable Silent Aim" then s.dep = s.dep and all(on(SA .. "Enable Silent Aim"), s.dep) or on(SA .. "Enable Silent Aim") end
        end
    end

    -- Home / Triggerbot: "Enable Triggerbot" is the master of the whole tab; the speed-up amount also needs "Speed Up Over Time"
    local TR = "Home/Triggerbot/"
    dep("Home", "Triggerbot", "left", "Speed Up Amount", on(TR .. "Speed Up Over Time"))
    local tbt = tabOf("Home", "Triggerbot")
    for _, side in ipairs({ "left", "right" }) do
        for _, s in ipairs(tbt[side]) do
            if s.l ~= "Enable Triggerbot" then s.dep = s.dep and all(on(TR .. "Enable Triggerbot"), s.dep) or on(TR .. "Enable Triggerbot") end
        end
    end

    -- Controls / Movement: the strength + extra settings only matter while at least one assist is on
    local M_ = "Controls/Movement/"
    local anyAssist = any(on(M_ .. "Jump Assistance"), on(M_ .. "Strafe Assistance"), on(M_ .. "Keep Direction"), on(M_ .. "Smooth Start"), on(M_ .. "Smooth Stop"))
    dep("Controls", "Movement", "left", "Assist Strength", anyAssist)
    dep("Controls", "Movement", "left", "Adaptive Intervals", anyAssist)
    dep("Controls", "Movement", "left", "Sync With Input", anyAssist)
    dep("Controls", "Movement", "left", "Respect Manual Input", any(on(M_ .. "Keep Direction"), on(M_ .. "Smooth Stop")))

    -- Home / Targeting: the hold time only counts when the target is NOT already kept ("Keep Current Target" / "Sticky Lock" off)
    dep("Home", "Targeting", "left", "Minimum Hold Time",
        function() return not Values["Home/Targeting/Keep Current Target"] and not Values["Targeting/Priority/Sticky Lock"] end)
    dep("Targeting", "Priority", "left", "Lock Strength", on("Targeting/Priority/Sticky Lock"))
    dep("Controls", "Bindings", "left", "Repeat Delay", on("Controls/Bindings/Ignore Repeated Input"))

    -- Visuals / Players (the ESP): "ESP Enabled" is the master of the tab; every value row hangs on its own toggle
    local PL = "Visuals/Players/"
    local function c3(n) return { n .. " Color", "Enemy " .. n .. " Color", "Friendly " .. n .. " Color" } end
    local function sub(master, labels)
        for _, l in ipairs(labels) do
            dep("Visuals", "Players", "left", l, on(PL .. master)); dep("Visuals", "Players", "right", l, on(PL .. master))
        end
    end
    sub("Box", { "Box Outline Color" }); sub("Box", c3("Box"))
    sub("Name", { "Use Display Name" }); sub("Name", c3("Name"))
    sub("Image", { "Image Style", "Image Opacity" }); sub("Image", c3("Image"))
    sub("Material", { "Material Type", "Material Opacity" }); sub("Material", c3("Material"))
    sub("Tool Text", { "Text Case" }); sub("Tool Text", c3("Tool Text"))
    sub("Tool Icon", c3("Tool Icon"))
    sub("Highlight", { "Highlight Behind Walls" }); sub("Highlight", c3("Highlight Fill")); sub("Highlight", c3("Highlight Outline"))
    sub("Armor Bar", { "Hide If No Armor", "Armor Gradient", "Armor Outline Color" }); sub("Armor Bar", c3("Armor"))
    dep("Visuals", "Players", "right", "Armor Gradient Color", all(on(PL .. "Armor Bar"), on(PL .. "Armor Gradient")))
    sub("Health Bar", { "Health Gradient", "Health Outline Color" }); sub("Health Bar", c3("Health"))
    dep("Visuals", "Players", "right", "Health Gradient Color", all(on(PL .. "Health Bar"), on(PL .. "Health Gradient")))
    sub("Health Text", { "Hide Text If Full" }); sub("Health Text", c3("Health Text"))
    dep("Visuals", "Players", "left", "3D Players Limit", on(PL .. "Highlight"))
    local plTab = tabOf("Visuals", "Players")
    for _, side in ipairs({ "left", "right" }) do
        for _, s in ipairs(plTab[side]) do
            if s.l ~= "ESP Enabled" then s.dep = s.dep and all(on(PL .. "ESP Enabled"), s.dep) or on(PL .. "ESP Enabled") end
        end
    end

    -- Visuals / Radar: everything hangs on "Active Indicator"; the tilt also needs the map
    local R = "Visuals/Radar/"
    for _, l in ipairs({ "Target Indicator", "Bind Hint", "Indicator Size", "Indicator Opacity", "Show Map", "Radar Range" }) do
        dep("Visuals", "Radar", "left", l, on(R .. "Active Indicator"))
    end
    dep("Visuals", "Radar", "left", "Map Tilt", all(on(R .. "Active Indicator"), on(R .. "Show Map")))

    -- Visuals / Lighting: every value row appears only with its toggle
    local LT = "Visuals/Lighting/"
    dep("Visuals", "Lighting", "left", "Time Of Day", on(LT .. "World Time"))
    for _, l in ipairs({ "Atmosphere Color", "Atmosphere Decay", "Haze", "Glare", "Offset", "Density" }) do dep("Visuals", "Lighting", "left", l, on(LT .. "Atmosphere")) end
    for _, l in ipairs({ "Ambient Color", "Outdoor Color" }) do dep("Visuals", "Lighting", "left", l, on(LT .. "Ambient")) end
    dep("Visuals", "Lighting", "right", "Saturation Amount", on(LT .. "Saturation"))
    dep("Visuals", "Lighting", "right", "Contrast Amount", on(LT .. "Contrast"))
    dep("Visuals", "Lighting", "right", "Tint Color", on(LT .. "Color Tint"))
    dep("Visuals", "Lighting", "right", "Aspect Value", on(LT .. "Aspect Ratio"))
    for _, l in ipairs({ "Crosshair Color", "Crosshair Size", "Crosshair Gap", "Crosshair Thickness", "Crosshair Spin" }) do dep("Visuals", "Lighting", "right", l, on(LT .. "Custom Crosshair")) end
    dep("Visuals", "Lighting", "right", "Spin Speed", all(on(LT .. "Custom Crosshair"), on(LT .. "Crosshair Spin")))

    -- Visuals / World + Local
    local WK, LK = "Visuals/World/", "Visuals/Local/"
    for _, l in ipairs({ "Weather Type", "Weather Color", "Weather Rate" }) do dep("Visuals", "World", "left", l, on(WK .. "Weather")) end
    for _, l in ipairs({ "Noise Sound", "Noise Volume" }) do dep("Visuals", "World", "left", l, on(WK .. "Background Noise")) end
    dep("Visuals", "World", "right", "Blur Amount", on(WK .. "Motion Blur"))
    for _, l in ipairs({ "Local Highlight Color", "Local Outline Color" }) do dep("Visuals", "Local", "left", l, on(LK .. "Character Highlight")) end
    for _, l in ipairs({ "Local Material Type", "Local Material Color" }) do dep("Visuals", "Local", "left", l, on(LK .. "Character Material")) end
    for _, l in ipairs({ "Tools Material Type", "Tools Material Color" }) do dep("Visuals", "Local", "left", l, on(LK .. "Material Tools")) end
    for _, l in ipairs({ "Tool Horizontal", "Tool Horizontal Speed", "Tool Vertical", "Tool Vertical Speed" }) do dep("Visuals", "Local", "right", l, on(LK .. "Animated Tools")) end
    for _, l in ipairs({ "Aura Color", "Aura Type" }) do dep("Visuals", "Local", "right", l, on(LK .. "Particle Aura")) end

    -- Visuals / Effects
    local FXK = "Visuals/Effects/"
    for _, l in ipairs({ "Tracer Style", "Tracer Color", "Tracer End Color", "Tracer Time" }) do dep("Visuals", "Effects", "left", l, on(FXK .. "Bullet Tracers")) end
    dep("Visuals", "Effects", "left", "Tracer End Color", all(on(FXK .. "Bullet Tracers"), function() return Values[FXK .. "Tracer Style"] ~= "line" end))
    for _, l in ipairs({ "Impact Style", "Impact Color", "Impact Animation", "Impact Time" }) do dep("Visuals", "Effects", "left", l, on(FXK .. "Bullet Impacts")) end
    dep("Visuals", "Effects", "right", "Particle Type", on(FXK .. "Hit Particles"))
    dep("Visuals", "Effects", "right", "Hit Sound Type", on(FXK .. "Hit Sound"))
    dep("Visuals", "Effects", "right", "Hit Volume", on(FXK .. "Hit Sound"))
    local anyHit = any(on(FXK .. "Hit Marker 2D"), on(FXK .. "Hit Marker 3D"), on(FXK .. "Damage Numbers"), on(FXK .. "Hit Skeleton"),
        on(FXK .. "Hit Particles"), on(FXK .. "Hit Overlay"), on(FXK .. "Hit Chams"), on(FXK .. "Hit Notifications"))
    for _, l in ipairs({ "Hit Color", "Kill Color", "Hit Effect Time" }) do dep("Visuals", "Effects", "right", l, anyHit) end

    -- Exploits
    dep("Exploits", "Misc", "right", "Fly Speed", on("Exploits/Misc/Fly"))
    dep("Exploits", "Misc", "right", "Fly Key", on("Exploits/Misc/Fly"))
    dep("Exploits", "Misc", "right", "Noclip Key", on("Exploits/Misc/Noclip"))
    dep("Exploits", "Automation", "left", "Interact Range", any(on("Exploits/Automation/Auto Collect"), on("Exploits/Automation/Auto Interact")))
    dep("Exploits", "Automation", "right", "Hop Delay", isnt("Exploits/Automation/Server Hop", "Disabled"))

    dep("Settings", "Overlay", "left", "Preview Mode", on("Settings/Overlay/Show ESP Preview"))
    dep("Settings", "Overlay", "left", "Preview Dock", on("Settings/Overlay/Show ESP Preview"))
    dep("Settings", "Overlay", "left", "Preview Emote", all(on("Settings/Overlay/Show ESP Preview"), function() return Values["Settings/Overlay/Preview Mode"] == "3D" end))
    dep("Settings", "Overlay", "right", "Preview Spin", all(on("Settings/Overlay/Show ESP Preview"), function() return Values["Settings/Overlay/Preview Mode"] == "3D" end))
end

-- ---------------------------------------------------------------- game logic
-- Called by the library once the menu core exists. ctx = the library's internals the features need (values, theme, widgets).
local function features(ctx)
    local Values, track, A, new, tw, clamp, round, setFont, corner = ctx.Values, ctx.track, ctx.A, ctx.new, ctx.tw, ctx.clamp, ctx.round, ctx.setFont, ctx.corner
    local THEMES, reg, STATUS, PAGES, FLAT, gui, Root, Scale = ctx.THEMES, ctx.reg, ctx.STATUS, ctx.PAGES, ctx.FLAT, ctx.gui, ctx.Root, ctx.Scale
    local icon, setMode, pill, tabPill, place, blur = ctx.icon, ctx.setMode, ctx.pill, ctx.tabPill, ctx.place, ctx.blur
    local getUI, getWinTL, getW, getH, getMode, getAnimOn = ctx.getUI, ctx.getWinTL, ctx.getW, ctx.getH, ctx.getMode, ctx.getAnimOn
    ENV.EXORA._pages = PAGES   -- test hook: the merged page tree (read-only)

-- ===================== FEATURES: core / HUD / targeting / aimbot / triggerbot / radar =====================
;(function()
    local Players = game:GetService("Players")
    local lp = Players.LocalPlayer
    local cam = workspace.CurrentCamera
    local V2, C3 = Vector2.new, Color3.fromRGB
    local F = {}
    ENV.EXORA._f = F
    F.White, F.Black = {}, {}
    -- Boom Hood (Da Hood-like): K.O / Dead / Armor / Reload live in Character.BodyEffects, guns carry an IsAGun attribute
    local BH = (game.PlaceId == 113415569818535 or game.GameId == 10749136746)
    F.BH = BH
    local function be(model, name)
        local b = model and model:FindFirstChild("BodyEffects")
        local v = b and b:FindFirstChild(name)
        return v and v.Value
    end
    F.be = be
    function F.downed(model) return BH and (be(model, "K.O") == true or be(model, "Dead") == true) or false end
    function F.gun(model)
        local t = model and model:FindFirstChildOfClass("Tool")
        return (t and t:GetAttribute("IsAGun")) and t or nil
    end
    ENV.EXORA.Whitelist, ENV.EXORA.Blacklist = F.White, F.Black   -- name -> true (Targeting/Filters whitelist/blacklist toggles use these)

    local MOUSE = {
        ["Mouse 1"] = Enum.UserInputType.MouseButton1, ["Mouse 2"] = Enum.UserInputType.MouseButton2, ["Mouse 3"] = Enum.UserInputType.MouseButton3,
    }
    local kc = {}
    local function keyOf(n)
        local k = kc[n]
        if k == nil then local ok, e = pcall(function() return Enum.KeyCode[n] end); k = ok and e or false; kc[n] = k end
        return k
    end
    function F.bound(n) return n ~= nil and n ~= "None" and n ~= "Mouse 4" end   -- Roblox has no mouse-4 input
    function F.down(n)
        if not F.bound(n) or UIS:GetFocusedTextBox() then return false end
        local m = MOUSE[n]
        if m then return UIS:IsMouseButtonPressed(m) end
        local k = keyOf(n)
        return k and UIS:IsKeyDown(k) or false
    end

    -- ---------- profiles (every tab with the right-hand "profile" column is one feature) ----------
    local ORDER = {}
    local function feat(id, label, path, key)
        local f = { id = id, label = label, p = path, latched = false, lt = 0, defKey = key }
        function f:get(k) return Values[self.p .. k] end
        ORDER[#ORDER + 1] = f; F[id] = f
        return f
    end
    local aim  = feat("aim", "Aimbot", "Home/Aimbot/", "Mouse 2")
    local trig = feat("trig", "Triggerbot", "Home/Triggerbot/", "Mouse 2")
    local tgt  = feat("tgt", "Targeting", "Home/Targeting/", "Mouse 4")
    local mov  = feat("mov", "Movement", "Controls/Movement/", "Mouse 4")
    local bnd  = feat("bnd", "Bindings", "Controls/Bindings/", "Mouse 4")
    local pes  = feat("plr", "ESP", "Visuals/Players/", "Mouse 4")
    local rad  = feat("rad", "Radar", "Visuals/Radar/", "Mouse 4")

    -- config hygiene (runs once, before the menu rows are built)
    for _, f in ipairs(ORDER) do
        if f:get("Activation Key") == "Mouse 4" and f.defKey ~= "Mouse 4" then Values[f.p .. "Activation Key"] = f.defKey end
        if Values["Controls/Bindings/Restore Last Bind"] == false then
            if Values[f.p .. "Activation Key"] ~= nil then Values[f.p .. "Activation Key"] = f.defKey end
        end
        if (f:get("Keep Last Mode") == false or Values["Controls/Bindings/Remember Profile"] == false) and f:get("Profile Mode") then
            Values[f.p .. "Profile Mode"] = "Default"
        end
    end

    local function held(f)
        local key = f:get("Activation Key")
        if not F.bound(key) then return false end
        if Values["Controls/Bindings/Require Modifier"] and not UIS:IsKeyDown(Enum.KeyCode.LeftAlt) then return false end
        if Values["Controls/Bindings/Prevent Conflicts"] and not Values["Controls/Bindings/Keep Shared Binds"] then
            for _, o in ipairs(ORDER) do
                if o == f then break end
                if o:get("Activation Key") == key then return false end
            end
        end
        return F.down(key)
    end
    -- unboundActive: what an unbound activation key means for this feature
    function F.active(f, unboundActive)
        if F.suspended() then return false end
        local key = f:get("Activation Key")
        local km = f:get("Key Mode")
        if km == "Always" then return true end
        if not F.bound(key) then return f.latched or unboundActive or false end
        if km == "Toggle" then return f.tog or f.latched or false end
        if held(f) then
            f.hs = f.hs or os.clock()
            if os.clock() - f.hs >= (f:get("Transition Delay") or 0) / 1000 then return true end
        else f.hs = nil end
        return f.latched
    end
    function F.gate(f) return f:get("Key Mode") == "Always" or (not F.bound(f:get("Activation Key"))) or F.active(f) end   -- visuals: always on unless a key is bound
    function F.suspended()
        local km = bnd:get("Key Mode")
        if km == "Always" then return true end
        if km == "Toggle" then return F.bound(bnd:get("Activation Key")) and (bnd.tog or false) end
        return F.bound(bnd:get("Activation Key")) and held(bnd)
    end

    local POL = { Balanced = 1, Fast = 1.7, Smooth = 0.55, Strict = 3 }
    function F.mods(f)
        local str = f:get("Profile Strength") or 50
        local pol = POL[f:get("Response Policy") or "Balanced"] or 1
        local mode = f:get("Profile Mode") or "Default"
        local m = (0.5 + str / 100) * pol
        if mode == "Legacy" then m = m * 1.35 elseif mode == "Custom" then m = (str / 50) * pol end
        return m, mode
    end

    -- ---------- toasts (profile changes, latch on/off) - same glass look as the menu ----------
    local OV = ENV.EXORA_OV
    local toasts = {}
    local toastHost
    if OV then
        toastHost = OV.new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 70) }, OV.gui)
        OV.new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, toastHost)
    end

    function F.toast(f, msg)
        if not OV then return end
        local ms = f and f:get("Indicator Duration") or 250
        local g = OV.glass("CanvasGroup", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), GroupTransparency = 1 }, toastHost, 9)
        OV.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 13) }, g)
        OV.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder }, g)
        local bar = OV.new("Frame", { Size = UDim2.fromOffset(3, 14), LayoutOrder = 1 }, g)
        OV.reg(bar, "BackgroundColor3", "purple"); OV.corner(bar)
        OV.lbl(g, 12, "text", Enum.FontWeight.Medium, { LayoutOrder = 2, Text = msg })
        OV.tw(g, { GroupTransparency = 0 }, 0.2)
        toasts[#toasts + 1] = { g = g, to = os.clock() + 1 + ms / 500 }
        while #toasts > 4 do local t = table.remove(toasts, 1); pcall(t.g.Destroy, t.g) end
    end
    for _, f in ipairs(ORDER) do
        if f:get("Profile Mode") ~= nil then
            ENV.EXORA.OnChanged(f.p .. "Profile Mode", function(v)
                if Values["Controls/Bindings/Confirm Profile Change"] then F.toast(f, f.label .. " profile confirmed: " .. tostring(v))
                elseif f:get("Show Profile Changes") then F.toast(f, f.label .. " profile: " .. tostring(v)) end
            end)
        end
    end

    local function hudUpdate(now)   -- expires toasts
        if not OV then return end
        for i = #toasts, 1, -1 do
            local t = toasts[i]
            if t.to < now and not t.out then t.out = true; t.kill = now + 0.35; OV.tw(t.g, { GroupTransparency = 1 }, 0.3) end
            if t.kill and t.kill < now then table.remove(toasts, i); pcall(t.g.Destroy, t.g) end
        end
    end

    -- ---------- targeting engine ----------
    local candByModel, cands, candAt, npcs, npcAt = {}, {}, -1, {}, -1e9
    local friend = setmetatable({}, {__mode = "k"})
    local friendsStopped = false
    track({Disconnect = function() friendsStopped = true; table.clear(friend) end})
    local function isFriend(p)
        local now = os.clock()
        local entry = friend[p]
        if entry and (entry.pending or now < entry.expires) then return entry.value ~= false end
        entry = {pending = true, expires = now + 30}
        friend[p] = entry
        task.spawn(function()
            local ok, result = pcall(lp.IsFriendsWith, lp, p.UserId)
            if friendsStopped or friend[p] ~= entry then return end
            entry.pending = false
            if ok then entry.value = result end
            entry.expires = os.clock() + (ok and 30 or 5)
        end)
        return true -- Do not fire while an Ignore Friends lookup is pending.
    end
    -- "teammate" now means a friendly player (your own list, Roblox friends, or the game's teams - see Targeting > Players)
    local function sameTeam(p) return (STATUS.get(p)) == "friendly" end
    local function teamOk(p)
        local s = STATUS.get(p)
        if s == "friendly" then return Values["Targeting/Players/Target Friendly"] and true or false end
        if s == "enemy" then return Values["Targeting/Players/Target Enemy"] ~= false end
        return Values["Targeting/Players/Target Neutral"] ~= false
    end
    local function staticOk(model, hum, p)
        local T = "Targeting/Filters/"
        if hum.Health <= 0 and not Values[T .. "Dead Targets"] then return false end
        if BH and not Values[T .. "Dead Targets"] and F.downed(model) then return false end   -- knocked-out / dead players
        local hp = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth * 100 or 0
        if hp < (Values[T .. "Min Health"] or 0) or hp > (Values[T .. "Max Health"] or 100) then return false end
        if Values[T .. "Ignore Forcefield"] and model:FindFirstChildOfClass("ForceField") then return false end
        if p then
            if not teamOk(p) then return false end
            if Values["Targeting/Priority/Ignore Friends"] and isFriend(p) then return false end
            if Values[T .. "Whitelist Enabled"] and next(F.White) and not F.White[p.Name] then return false end
            if Values[T .. "Blacklist Enabled"] and F.Black[p.Name] then return false end
        end
        if Values["Targeting/Priority/Ignore Invisible"] then
            local h = model:FindFirstChild("Head")
            if h and h.Transparency > 0.95 then return false end
        end
        return true
    end
    local function addCand(list, model, hum, p)
        local root, head = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Head")
        if not (root and head) then return end
        local c = { model = model, hum = hum, plr = p, root = root, head = head,
            torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or root,
            name = p and p.DisplayName or model.Name }
        list[#list + 1] = c; candByModel[model] = c
    end
    local function rebuild(now)
        local iv = 1 / math.clamp(Values["Targeting/Filters/Scan Rate"] or 60, 10, 240)
        if Values["Settings/Interface/Reduce Background Work"] then iv = iv * 2 end
        if now - candAt < iv then return end
        candAt = now
        cands, candByModel = {}, {}
        local T = "Targeting/Filters/"
        if Values[T .. "Players"] ~= false then
            for _, p in ipairs(Players:GetPlayers()) do
                local ch = p ~= lp and p.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                if hum and staticOk(ch, hum, p) then addCand(cands, ch, hum, p) end
            end
        end
        if Values[T .. "NPCs"] then
            if now - npcAt > 3 then
                npcAt = now; npcs = {}
                for _, d in ipairs(workspace:GetDescendants()) do
                    local shop = BH and workspace:FindFirstChild("MAP")   -- the map is full of shop mannequins, not targets
                    if d:IsA("Humanoid") and d.Parent and d.Parent:IsA("Model") and not Players:GetPlayerFromCharacter(d.Parent)
                        and not (shop and d.Parent:IsDescendantOf(shop)) then npcs[#npcs + 1] = d end
                end
            end
            for _, hum in ipairs(npcs) do
                local m = hum.Parent
                if m and m.Parent and m ~= lp.Character and staticOk(m, hum, nil) then addCand(cands, m, hum, nil) end
            end
        end
    end

    local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
    local visCache = setmetatable({}, { __mode = "k" })
    -- things bullets/sight lines ignore in Boom Hood (blood, debris, shop models, aim lines)
    local function junk()
        local t = {}
        if BH then
            for _, n in ipairs({ "Ignored", "AimLines" }) do local x = workspace:FindFirstChild(n); if x then t[#t + 1] = x end end
        end
        return t
    end
    local function visible(c, pos, now, ttl)
        local e = visCache[c.model]
        if e and ttl ~= 0 and now - e.t < (ttl or 0.1) then return e.v end
        local f = junk(); f[#f + 1] = lp.Character; f[#f + 1] = c.model
        rp.RespectCanCollide = true   -- invisible hitboxes / trigger zones do not block sight
        rp.FilterDescendantsInstances = f
        local o = cam.CFrame.Position
        local v = workspace:Raycast(o, pos - o, rp) == nil
        visCache[c.model] = { t = now, v = v }
        return v
    end

    local function cursorPos()
        if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then return cam.ViewportSize / 2 end
        return UIS:GetMouseLocation() - game:GetService("GuiService"):GetGuiInset()   -- viewport space (the top bar is not part of it)
    end
    local function partOf(c, cur, mode)
        local p = mode or Values["Targeting/Priority/Primary Part"] or "Head"
        if p == "Head" then return c.head elseif p == "Torso" then return c.torso end
        local best, bd = c.head, 1e9
        for _, q in ipairs({ c.head, c.torso, c.root }) do
            local s, on = cam:WorldToViewportPoint(q.Position)
            if on then local d = (V2(s.X, s.Y) - cur).Magnitude; if d < bd then best, bd = q, d end end
        end
        return best
    end

    -- opts: maxDist, needVis, radius (px override), noFov
    local function pick(opts, now)
        rebuild(now)
        local vp = cam.ViewportSize
        local cur = cursorPos()
        local cpos, look = cam.CFrame.Position, cam.CFrame.LookVector
        local fov = Values["Targeting/Priority/Field Of View"] or 90
        local radius = opts.radius or ((tgt:get("Detection Radius") or 45) / 100 * vp.Y)
        local limit = (aim:get("Limit Distance") or 70) / 100 * vp.Y
        local pm = Values["Home/Targeting/Target Priority"] or "Automatic"
        local list = {}
        for _, c in ipairs(cands) do
            if c.root.Parent and (c.hum.Health > 0 or Values["Targeting/Filters/Dead Targets"]) then
                local part = partOf(c, cur, opts.part)
                local pos = part.Position
                local dist = (pos - cpos).Magnitude
                if opts.maxDist == nil or opts.maxDist <= 0 or dist <= opts.maxDist then
                    local dir = (pos - cpos).Unit
                    local ang = math.deg(math.acos(math.clamp(look:Dot(dir), -1, 1)))
                    local s, on = cam:WorldToViewportPoint(pos)
                    if on and s.Z > 0 and (opts.noFov or fov >= 360 or ang <= fov / 2) then
                        local sd = (V2(s.X, s.Y) - cur).Magnitude
                        if sd <= radius and (opts.radius or sd <= limit) then
                            list[#list + 1] = { c = c, part = part, dist = dist, sd = sd,
                                hp = c.hum.MaxHealth > 0 and c.hum.Health / c.hum.MaxHealth * 100 or 0, ang = ang }
                        end
                    end
                end
            end
        end
        -- visibility only for what survived the cheap checks
        local needVis = opts.needVis or Values["Targeting/Priority/Wall Check"] or aim:get("Visible Targets") or aim:get("Respect Visibility") or tgt:get("Visible Targets")
        if needVis and not opts.noVis then
            local keep = {}
            for _, e in ipairs(list) do if visible(e.c, e.part.Position, now) then keep[#keep + 1] = e end end
            list = keep
        end
        if #list == 0 then return nil end
        local maxT = Values["Targeting/Priority/Max Targets"] or 3
        if #list > maxT then
            local sm = Values["Targeting/Priority/Sort Mode"] or "Distance"
            local key = sm == "Health" and "hp" or sm == "Angle" and "ang" or "dist"
            table.sort(list, function(a, b) return a[key] < b[key] end)
            for i = #list, maxT + 1, -1 do list[i] = nil end
        end
        local preferNear, preferCur, preferLow = tgt:get("Prefer Nearest"), Values["Targeting/Priority/Prefer Closest To Cursor"], Values["Targeting/Priority/Prefer Low Health"]
        local best, bs
        for _, e in ipairs(list) do
            if not (F.skipModel == e.c.model) then
                local s
                if pm == "Nearest" then s = e.dist elseif pm == "Lowest Health" then s = e.hp elseif pm == "Crosshair" then s = e.sd
                else s = e.sd + e.dist * 0.1 end
                if preferNear then s = s + e.dist * 2 end
                if preferCur then s = s + e.sd * 2 end
                if preferLow then s = s + e.hp * 3 end
                if not bs or s < bs then best, bs = e, s end
            end
        end
        return best
    end

    -- ---------- aimbot ----------
    local manualAt, mouseSpeed, speedAt = 0, 0, 0
    local ownMoveAt = 0   -- when the aimbot itself last moved the mouse (those events are not "manual input")
    track(UIS.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseMovement then
            local m = i.Delta.Magnitude
            if os.clock() - ownMoveAt < 0.05 then return end
            mouseSpeed, speedAt = m, os.clock()
            if m > 6 then manualAt = os.clock() end
        end
    end))
    local lastPick, lockedAt = 0, 0
    local cur_ = nil   -- {c, part}
    F.target = nil

    local function reloading()
        local ch = lp.Character
        if BH and be(ch, "Reload") == true then return true end
        local tool = ch and ch:FindFirstChildOfClass("Tool")
        if not tool then return false end
        if tool:GetAttribute("Reloading") or tool:GetAttribute("IsReloading") then return true end
        local v = tool:FindFirstChild("Reloading") or tool:FindFirstChild("IsReloading")
        return v ~= nil and v:IsA("ValueBase") and v.Value == true
    end

    local function commonGate(f, now)
        if not f:get("Enable Aimbot") and f == aim then return false end
        if tgt:get("Pause In Menus") and ENV.EXORA.IsVisible and ENV.EXORA.IsVisible() then return false end
        if tgt:get("Block While Typing") and UIS:GetFocusedTextBox() then return false end
        if tgt:get("Only While Aiming") and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return false end
        if not F.gate(tgt) then return false end
        return true
    end

    local function aimStep(dt)
        local now = os.clock()
        cam = workspace.CurrentCamera
        aim.state = nil
        if not aim:get("Enable Aimbot") then cur_, F.target = nil, nil; return end
        aim.state = "idle"
        if not commonGate(aim, now) or not F.active(aim, true) then cur_, F.target = nil, nil; return end
        if aim:get("Ignore While Reloading") and reloading() then aim.state = "reloading"; return end
        if aim:get("Release On Manual Input") and now - manualAt < 0.25 then return end

        local maxD = aim:get("Maximum Distance") or 0
        if BH then
            -- only with a gun in hand, and never past the gun's own range
            local gun = F.gun(lp.Character)
            if not gun then cur_, F.target = nil, nil; aim.state = "no gun"; return end
            local rng = gun:FindFirstChild("Range")
            if rng and rng.Value > 0 and (maxD <= 0 or rng.Value < maxD) then maxD = rng.Value end
        end
        -- keep / switch target
        if F.switch then F.switch = false; if cur_ then F.skipModel = cur_.c.model end; cur_ = nil end
        local keep = cur_ and cur_.c.root.Parent and cur_.c.hum.Health > 0
            and (tgt:get("Keep Current Target") or Values["Targeting/Priority/Sticky Lock"] or now - lockedAt < (tgt:get("Minimum Hold Time") or 0) / 1000)
        if not keep and now - lastPick > 1 / 30 then
            lastPick = now
            -- Mouse mode: look at the whole screen (and behind), not only near the crosshair
            local mouseMode = aim:get("Target Mode") ~= "Camera" and mousemoverel ~= nil
            local e = pick(mouseMode and { maxDist = maxD, radius = 1e5, noFov = true } or { maxDist = maxD }, now)
            if e then
                if not cur_ or cur_.c ~= e.c then lockedAt = now end
                cur_ = { c = e.c, part = e.part }
            else cur_ = nil end
            F.skipModel = nil
        end
        if cur_ and not (cur_.c.root.Parent and cur_.part.Parent) then cur_ = nil end
        if not cur_ then
            F.target = nil
            if tgt:get("Require Valid Target") then return end
            aim.state = "ACTIVE (no target)"
            return
        end
        F.target = cur_.c
        local part = cur_.part
        local pos = part.Position
        local cpos = cam.CFrame.Position
        local dist = (pos - cpos).Magnitude
        F.targetDist = dist
        if aim:get("Follow Movement") then
            local v = part.AssemblyLinearVelocity
            pos = pos + v * (0.06 + dist / 2500)
        end
        -- Target Mode "Mouse": move the mouse towards the target (the camera is never written to directly), works from anywhere on screen
        if aim:get("Target Mode") ~= "Camera" and mousemoverel then
            local m = F.mods(aim)
            local s3, onScr = cam:WorldToViewportPoint(pos)
            local cp2 = cursorPos()
            local dx, dy
            if onScr and s3.Z > 0 then
                dx, dy = s3.X - cp2.X, s3.Y - cp2.Y
            else   -- target is behind / off screen: turn towards its side first
                local lp3 = cam.CFrame:PointToObjectSpace(pos)
                dx, dy = (lp3.X >= 0 and 1 or -1) * cam.ViewportSize.X * 0.25, 0
            end
            local a
            if not aim:get("Smooth Transitions") then a = 0.6
            else
                local s = (aim:get("Response Speed") or 35) / 100
                a = math.clamp(1 - math.exp(-(4 + s * 40) * m * dt), 0.02, 0.6)
                if aim:get("Ease Near Target") then a = a * math.clamp(math.sqrt(dx * dx + dy * dy) / 80, 0.25, 1) end
            end
            ownMoveAt = os.clock()
            pcall(mousemoverel, dx * a, dy * a)
            aim.state = "LOCKED " .. cur_.c.name
            return
        end
        -- Boom Hood shoots where the cursor points, so rotate the camera until the *cursor ray* hits the target
        -- (with shift-lock the cursor is the screen centre, so this is the same thing)
        local cp = cursorPos()
        local ray = cam:ViewportPointToRay(cp.X, cp.Y).Direction
        local wantDir = (pos - cpos).Unit
        local axis = ray:Cross(wantDir)
        local angDeg = math.deg(math.acos(math.clamp(ray:Dot(wantDir), -1, 1)))
        local desired = axis.Magnitude > 1e-5
            and (CFrame.new(cpos) * (CFrame.fromAxisAngle(axis.Unit, math.rad(angDeg)) * cam.CFrame.Rotation))
            or cam.CFrame
        local m = F.mods(aim)
        local alpha
        if not aim:get("Smooth Transitions") then alpha = 1
        else
            local s = (aim:get("Response Speed") or 35) / 100
            local k = (4 + s * 40) * m
            local lock = Values["Targeting/Priority/Lock Strength"] or 60
            if Values["Targeting/Priority/Sticky Lock"] then k = k * (0.4 + lock / 100 * 1.2) end
            if aim:get("Ease Near Target") then k = k * math.clamp(angDeg / 8, 0.25, 1) end
            if aim:get("Adaptive Response") or select(2, F.mods(aim)) == "Adaptive" then k = k * math.clamp(0.6 + dist / 200, 0.6, 1.6) end
            alpha = 1 - math.exp(-k * dt)
        end
        cam.CFrame = cam.CFrame:Lerp(desired, math.clamp(alpha, 0, 1))
        aim.state = "LOCKED " .. cur_.c.name
    end
    local okBind = pcall(function() RunService:BindToRenderStep("ExoraAim", Enum.RenderPriority.Camera.Value + 1, aimStep) end)
    if okBind then track({ Disconnect = function() pcall(function() RunService:UnbindFromRenderStep("ExoraAim") end) end }) end

    -- Validate from the actual weapon origin on every shot, independently of camera visibility.
    F.shotFocused = true
    track(UIS.WindowFocusReleased:Connect(function() F.shotFocused = false end))
    track(UIS.WindowFocused:Connect(function() F.shotFocused = true end))
    function F.shotInputBlocked()
        return not F.shotFocused or UIS:GetFocusedTextBox() ~= nil
            or game:GetService("GuiService").MenuIsOpen or F.suspended()
    end
    function F.shotRange(tool, requested, configured)
        local value = tool and tool:FindFirstChild("Range")
        local limit = value and (value:IsA("NumberValue") or value:IsA("IntValue")) and value.Value
            or (tool and tool:GetAttribute("Range"))
        if type(limit) ~= "number" or limit ~= limit or limit <= 0 or limit == math.huge then return nil end
        if requested ~= nil and (type(requested) ~= "number" or requested <= 0) then return nil end
        for _, n in ipairs({requested or limit, configured or limit}) do
            if type(n) ~= "number" or n ~= n or n == math.huge then return nil end
            if n > 0 then limit = math.min(limit, n) end
        end
        return limit
    end
    function F.shotOrigin(tool)
        local handle = tool and tool:FindFirstChild("Handle")
        local muzzle = handle and handle:FindFirstChild("Muzzle")
        return muzzle and muzzle:IsA("Attachment") and muzzle.WorldPosition or nil
    end
    function F.shotValid(tool, c, part, origin, limit)
        local ch = lp.Character
        local ownHum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not ch or not ownHum or ownHum.Health <= 0 or F.downed(ch) or reloading() then return false end
        if not tool or tool.Parent ~= ch or not tool.Enabled or not c or not c.model.Parent
            or not c.hum.Parent or c.hum.Health <= 0 or (c.plr and c.plr.Character ~= c.model)
            or not part or not part:IsDescendantOf(c.model) or not staticOk(c.model, c.hum, c.plr) then return false end
        if typeof(origin) ~= "Vector3" or not limit then return false end
        local direction = part.Position - origin
        local distance = direction.Magnitude
        if distance ~= distance or distance < 0.001 or distance > limit then return false end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        local excluded = junk(); excluded[#excluded + 1] = ch; excluded[#excluded + 1] = c.model
        for skipped = 0, 8 do
            params.FilterDescendantsInstances = excluded
            local hit = workspace:Raycast(origin, direction, params)
            if not hit then return true end
            local p = hit.Instance
            if not p:IsA("BasePart") or p.CanCollide or p.Transparency < 0.95 or skipped == 8 then return false end
            local ancestor = p.Parent
            while ancestor and ancestor ~= workspace do
                if ancestor:IsA("Model") and ancestor:FindFirstChildOfClass("Humanoid") then return false end
                ancestor = ancestor.Parent
            end
            excluded[#excluded + 1] = p
        end
        return false
    end

    -- ---------- silent aim (Boom Hood) ----------
    -- The gun script asks GunModule.getAim(origin, range) for the shot direction (normally the cursor). While silent aim has a
    -- target we answer with "from the muzzle towards the target part", so the bullet really flies there and the camera never moves.
    ;(function()
        local sil = { id = "sil", label = "Silent Aim", p = "Home/Silent Aim/", latched = false, lt = 0, defKey = "Mouse 4" }
        function sil:get(k) return Values[self.p .. k] end
        ORDER[#ORDER + 1] = sil; F.sil = sil
        if not BH then return end
        local okm, GM = pcall(function()
            local mods = game:GetService("ReplicatedStorage"):WaitForChild("Modules", 5)
            return require(mods:WaitForChild("GunModule", 5))
        end)
        if not (okm and type(GM) == "table" and type(GM.getAim) == "function") then warn("EXORA silent aim: GunModule not found"); return end
        local orig = GM.getAim

        local cur, lastP = nil, 0
        local rollAt, rollOk = 0, true
        local circ
        if Drawing then
            pcall(function()
                circ = Drawing.new("Circle")
                circ.Thickness = 1; circ.NumSides = 64; circ.Filled = false; circ.Color = Color3.fromRGB(176, 150, 255); circ.Transparency = 0.7; circ.Visible = false
            end)
        end

        local function step()
            local now = os.clock()
            sil.state = nil
            local on = sil:get("Enable Silent Aim")
            if circ then
                local show = on and sil:get("Show FOV Circle") and not (ENV.EXORA.IsVisible and ENV.EXORA.IsVisible())
                circ.Visible = show and true or false
                if show then circ.Position = cursorPos(); circ.Radius = sil:get("Silent FOV") or 160 end
            end
            if not on then cur = nil; return end
            sil.state = "idle"
            if F.suspended() or not F.active(sil, true) then cur = nil; return end
            if tgt:get("Pause In Menus") and ENV.EXORA.IsVisible and ENV.EXORA.IsVisible() then cur = nil; return end
            local gun = F.gun(lp.Character)
            if not gun then cur = nil; sil.state = "no gun"; return end
            if sil:get("Ignore While Reloading") and reloading() then cur = nil; sil.state = "reloading"; return end
            local maxD = sil:get("Maximum Distance") or 0
            local rng = gun:FindFirstChild("Range")
            if rng and rng.Value > 0 and (maxD <= 0 or rng.Value < maxD) then maxD = rng.Value end
            if now - lastP > 1 / 30 then
                lastP = now
                local wall = sil:get("Wall Check")
                local e = pick({ maxDist = maxD, radius = sil:get("Silent FOV") or 160, noFov = true, needVis = wall and true or false,
                    noVis = not wall, part = sil:get("Hit Part") or "Head" }, now)
                cur = e and { c = e.c, part = e.part, tool = gun } or nil
            end
            if cur and not (cur.c.root.Parent and cur.part.Parent and cur.c.hum.Health > 0) then cur = nil end
            if cur then sil.state = "LOCKED " .. cur.c.name end
        end
        track(RunService.Heartbeat:Connect(function() local ok, e = pcall(step); if not ok then warn("EXORA silent aim: " .. tostring(e)) end end))

        local function candidate(origin, range)
            local t = cur
            if not sil:get("Enable Silent Aim") or F.shotInputBlocked() or not F.active(sil, true)
                or not commonGate(sil, os.clock()) then return nil end
            local gun = F.gun(lp.Character)
            if not t or t.tool ~= gun or not t.part.Parent then return nil end
            local limit = F.shotRange(gun, range, sil:get("Maximum Distance"))
            local point, onScreen = cam:WorldToViewportPoint(t.part.Position)
            if not onScreen or point.Z <= 0 or (V2(point.X, point.Y) - cursorPos()).Magnitude > (sil:get("Silent FOV") or 160) then return nil end
            if not F.shotValid(gun, t.c, t.part, origin, limit) then return nil end
            local now = os.clock()
            if now - rollAt > 0.25 then
                rollAt = now
                rollOk = math.random() * 100 < (sil:get("Hit Chance") or 100)
            end
            return rollOk and t or nil
        end
        F.silentCandidate = candidate
        local function wrapper(origin, range, ...)
            local t = candidate(origin, range)
            if t then
                local direction = t.part.Position - origin
                return direction.Unit, direction.Magnitude
            end
            return orig(origin, range, ...)
        end

        GM.getAim = wrapper
        track({ Disconnect = function()
            cur = nil
            if F.silentCandidate == candidate then F.silentCandidate = nil end
            if GM.getAim == wrapper then GM.getAim = orig end
            if circ then pcall(function() circ:Remove() end) end
        end })
    end)()

    -- ---------- triggerbot ----------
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

    local timer = newTriggerState()
    local pulse, pulseAt, stopped = nil, 0, false
    local ammoSeen = setmetatable({}, {__mode = "k"})
    local function release()
        if pulse then local tool = pulse; pulse = nil; pcall(tool.Deactivate, tool) end
    end
    local function reset() timer:reset(); release() end
    local function cursorTarget()
        local cur = cursorPos()
        local ray = cam:ViewportPointToRay(cur.X, cur.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local excluded = junk(); excluded[#excluded + 1] = lp.Character
        for skipped = 0, 8 do
            params.FilterDescendantsInstances = excluded
            local result = workspace:Raycast(ray.Origin, ray.Direction * 15000, params)
            if not result then return nil end
            local part, ancestor = result.Instance, result.Instance
            while ancestor and ancestor ~= workspace do
                if candByModel[ancestor] then return candByModel[ancestor], part end
                if ancestor:IsA("Model") and ancestor:FindFirstChildOfClass("Humanoid") then return nil end
                ancestor = ancestor.Parent
            end
            if not part:IsA("BasePart") or part.CanCollide or part.Transparency < 0.95 or skipped == 8 then return nil end
            excluded[#excluded + 1] = part
        end
    end
    local function trigStep()
        local now = os.clock()
        if pulse and now > pulseAt then release() end
        trig.state = nil
        if stopped or not trig:get("Enable Triggerbot") or F.shotInputBlocked()
            or not commonGate(trig, now) or not F.active(trig, false) then reset(); return end
        if not F.bound(trig:get("Activation Key")) and not trig.latched and trig:get("Key Mode") ~= "Always" then reset(); return end
        if trig:get("Only When Aiming") and not (UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
            or aim.state and aim.state:sub(1, 6) == "LOCKED") then reset(); return end
        local tool = F.gun(lp.Character)
        local ammo = tool and tool:FindFirstChild("Ammo")
        if not tool or not tool.Enabled or not ammo or not (ammo:IsA("IntValue") or ammo:IsA("NumberValue")) then reset(); return end
        local cd = tool:FindFirstChild("ShootingCooldown")
        local cooldown = cd and (cd:IsA("NumberValue") or cd:IsA("IntValue")) and cd.Value or tool:GetAttribute("ShootingCooldown")
        if type(cooldown) ~= "number" or cooldown ~= cooldown or cooldown < 0 or cooldown == math.huge then cooldown = 0.1 end
        cooldown = math.max(cooldown, 0.03)
        local count = ammo.Value
        if ammoSeen[tool] and count < ammoSeen[tool] then timer:noteShot(tool, now, cooldown) end
        ammoSeen[tool] = count
        if count < 1 or reloading() then reset(); return end
        if trig:get("Pause On Fast Mouse") and now - speedAt < 0.05 and mouseSpeed > 20 then reset(); return end
        rebuild(now)
        local origin, limit = F.shotOrigin(tool), F.shotRange(tool)
        local silent = origin and F.silentCandidate and F.silentCandidate(origin, limit)
        local c, part = cursorTarget()
        if silent then
            if trig:get("Must See Target") and (not c or c.model ~= silent.c.model) then reset(); return end
            c, part = silent.c, silent.part
        end
        if not c or (trig:get("Ignore Teammates") and c.plr and sameTeam(c.plr))
            or (trig:get("Forcefield Check") and c.model:FindFirstChildOfClass("ForceField"))
            or not F.shotValid(tool, c, part, origin, limit) then reset(); return end
        local mods = math.max(F.mods(trig), 0.2)
        local policy = tostring(trig:get("Key Mode")) .. ":" .. tostring(trig:get("Activation Key"))
            .. ":" .. tostring(trig:get("Must See Target")) .. ":" .. tostring(trig:get("Only When Aiming"))
        local delay = (100 - math.clamp(trig:get("Reaction Speed") or 25, 0, 100)) / 100 * 0.06 / mods
        if trig:get("Slow First Shot") then delay = delay + 0.025 / mods end
        if trig:get("Wait For Steady Aim") then delay = math.max(delay, 0.04) end
        local candidate = {player = c.plr, character = c.model, tool = tool}
        trig.state = "on target"
        if not timer:ready(now, candidate, policy, delay, false) then return end
        local interval = cooldown + 0.005
        if trig:get("Speed Up Over Time") then
            local curve = 0.5 + (trig:get("Speed Up Amount") or 45) / 50
            local progress = math.min(1, (now - timer.acquiredAt) ^ curve)
            interval = interval * (1 + 0.6 * (1 - progress))
        end
        local ok, err = pcall(tool.Activate, tool)
        timer:noteShot(tool, now, interval)
        if not ok then reset(); error(err) end
        timer:consume(now, tool, interval)
        pulse, pulseAt = tool, now
        trig.state = "FIRING"
    end
    local lastWarning = -math.huge
    track(RunService.RenderStepped:Connect(function()
        if stopped then return end
        local ok, err = pcall(trigStep)
        if not ok then
            reset()
            if os.clock() - lastWarning > 5 then lastWarning = os.clock(); warn("EXORA trigger: " .. tostring(err)) end
        end
    end))
    track(UIS.WindowFocusReleased:Connect(reset))
    track(UIS.WindowFocused:Connect(reset))
    track(UIS.TextBoxFocused:Connect(reset))
    track(UIS.InputEnded:Connect(function()
        if not F.active(trig, false) then reset() end
    end))
    track({Disconnect = function() stopped = true; timer:stop(); release() end})
    end


    -- secondary keys (latch) + switch-target key
    track(UIS.InputBegan:Connect(function(i, gpe)
        if gpe and not Values["Controls/Bindings/Allow Global Binds"] then return end
        if UIS:GetFocusedTextBox() then return end
        local name
        if i.UserInputType == Enum.UserInputType.Keyboard then name = i.KeyCode.Name
        else for n, t in pairs(MOUSE) do if t == i.UserInputType then name = n end end end
        if not name then return end
        local t = os.clock()
        if name == Values["Targeting/Priority/Switch Target Key"] then F.switch = true end
        for _, f in ipairs(ORDER) do
            if f:get("Key Mode") == "Toggle" and f:get("Activation Key") == name and F.bound(name) and t - (f.tt or 0) > 0.12 then
                f.tt = t; f.tog = not f.tog
                F.toast(f, f.label .. (f.tog and " on" or " off"))
            end
            if f:get("Secondary Key") == name and F.bound(name) then
                local debounce = Values["Controls/Bindings/Ignore Repeated Input"] and (Values["Controls/Bindings/Repeat Delay"] or 0) / 1000 or 0
                local sm = f:get("Secondary Mode") or "Toggle"
                if sm == "Hold" then
                    f.latched = true
                elseif sm == "Toggle" and t - f.lt >= debounce then
                    f.lt = t; f.latched = not f.latched
                    F.toast(f, f.label .. (f.latched and " latched on" or " latched off"))
                end
            end
        end
    end))
    track(UIS.InputEnded:Connect(function(i)
        local name
        if i.UserInputType == Enum.UserInputType.Keyboard then name = i.KeyCode.Name
        else for n, t in pairs(MOUSE) do if t == i.UserInputType then name = n end end end
        if not name then return end
        for _, f in ipairs(ORDER) do
            if f:get("Secondary Key") == name and f:get("Secondary Mode") == "Hold" then f.latched = false end
        end
    end))
    -- Secondary Mode "Always": the lock is simply permanently on (while a key is bound or not)
    track(RunService.Heartbeat:Connect(function()
        for _, f in ipairs(ORDER) do
            if f:get("Secondary Mode") == "Always" then f.latched = true
            elseif f.always then f.always = nil; f.latched = false end
            if f:get("Secondary Mode") == "Always" then f.always = true end
        end
    end))

    -- ---------- radar: glass disc with a real 3D map (tilted camera, low-poly blocks) ----------
    local R, M = {}, {}
    local FOV_MAP = 35
    local TANH = math.tan(math.rad(FOV_MAP / 2))
    if OV then
        local r0 = 100
        R.fr = OV.glass("Frame", { Size = UDim2.fromOffset(r0 * 2, r0 * 2), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 120), Visible = false }, OV.gui, true)
        local rgrip = OV.gripBtn(R.fr); rgrip.AnchorPoint = Vector2.new(0.5, 0); rgrip.Position = UDim2.new(0.5, 0, 0, 3)
        R.win = OV.drag(R.fr, rgrip, "Radar", rgrip)   -- only the dots move the radar
        M.vp = OV.new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1,
            Ambient = Color3.fromRGB(165, 168, 180), LightColor = Color3.fromRGB(160, 158, 150), LightDirection = Vector3.new(-0.45, -0.8, -0.35), Visible = false }, R.fr)
        OV.corner(M.vp)
        M.cam = Instance.new("Camera"); M.cam.FieldOfView = FOV_MAP; M.cam.Parent = M.vp; M.vp.CurrentCamera = M.cam
        M.cf = CFrame.new()
        M.dim = OV.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 1, Visible = false }, R.fr)
        OV.corner(M.dim)
        -- flat-radar decoration (ring + cross), only used when the map is off
        R.flat = {}
        local ring = OV.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5) }, R.fr)
        OV.corner(ring)
        local rs = OV.new("UIStroke", { Thickness = 1 }, ring); OV.reg(rs, "Color", "divider"); OV.reg(rs, "Transparency", "dividerT")
        R.flat[1] = ring
        for i = 1, 2 do
            local ln = OV.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
                Size = i == 1 and UDim2.new(1, -16, 0, 1) or UDim2.new(0, 1, 1, -16) }, R.fr)
            OV.reg(ln, "BackgroundColor3", "divider"); OV.reg(ln, "BackgroundTransparency", "dividerT")
            R.flat[#R.flat + 1] = ln
        end
        R.me = OV.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, 7), ZIndex = 3 }, R.fr)
        OV.corner(R.me); OV.reg(R.me, "BackgroundColor3", "accent")
        R.tip = OV.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -5), Size = UDim2.fromOffset(2, 9), ZIndex = 3 }, R.fr)
        OV.corner(R.tip); OV.reg(R.tip, "BackgroundColor3", "purple")
        R.hint = OV.lbl(R.fr, 10, "sub", nil, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Visible = false })
        R.dots = {}
        for i = 1, 64 do
            local d = OV.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), Visible = false, ZIndex = 2 }, R.fr)
            OV.corner(d); R.dots[i] = d
        end
        R.hl = OV.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(30, 30), Visible = false }, OV.gui)
        OV.corner(R.hl, 9)
        local hs = OV.new("UIStroke", { Thickness = 1.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, R.hl); OV.reg(hs, "Color", "purple")
    end

    -- Map data: the world is cut into 128-stud cells. A cell is built once (low-poly copies of its biggest parts: plain
    -- blocks instead of cloned meshes, so it is cheap to build and to draw) and then only re-parented in and out of the
    -- viewport. Cells are built one at a time, nearest first, in slices - no frame hitches, and nothing is rebuilt when you walk back.
    local CELL, BUDGET, PER_CELL = 128, 800, 60   -- the viewport re-renders every part each time the camera moves: keep it small
    local cells, cellsBuilt, building = {}, 0, false
    local seenPart = setmetatable({}, { __mode = "k" })
    local mapParams = OverlapParams.new()
    mapParams.FilterType = Enum.RaycastFilterType.Exclude
    local function buildCell(cx, cz, oy)
        local c = { folder = Instance.new("Folder"), n = 0, shown = false }
        local excl = { lp.Character, workspace.CurrentCamera }
        for _, n in ipairs({ "Players", "Ignored", "AimLines" }) do local x = workspace:FindFirstChild(n); if x then excl[#excl + 1] = x end end
        mapParams.FilterDescendantsInstances = excl
        local parts = workspace:GetPartBoundsInBox(CFrame.new((cx + 0.5) * CELL, oy, (cz + 0.5) * CELL), Vector3.new(CELL, 700, CELL), mapParams)
        local list = {}
        for _, p in ipairs(parts) do
            if not seenPart[p] and p.Transparency < 0.8 and p.ClassName ~= "Terrain" then
                local s = p.Size
                if math.max(s.X, s.Y, s.Z) >= 4 then list[#list + 1] = { p, s.X * s.Y * s.Z } end
            end
        end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        for i = 1, math.min(#list, PER_CELL) do
            local p = list[i][1]
            seenPart[p] = true
            local b
            if p:IsA("WedgePart") then b = Instance.new("WedgePart")
            else
                b = Instance.new("Part")
                if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then b.Shape = p.Shape end
            end
            b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
            b.Size, b.CFrame, b.Color, b.Material = p.Size, p.CFrame, p.Color, Enum.Material.SmoothPlastic
            b.Parent = c.folder
            c.n = c.n + 1
            if i % 40 == 0 then task.wait() end
        end
        c.built = true
        cells[cx .. "," .. cz] = c
        cellsBuilt = cellsBuilt + 1
    end

    local selSig = nil
    local function updateMap(origin, look, range, op, tilt)
        M.vp.Visible, M.dim.Visible = true, true
        M.vp.ImageTransparency = 0.05 + (1 - op) * 0.6
        M.dim.BackgroundTransparency = 0.5 + (1 - op) * 0.45
        -- which cells are visible / which one to build next (only recomputed when something changed)
        local sig = math.floor(origin.X / 32) .. ":" .. math.floor(origin.Z / 32) .. ":" .. range .. ":" .. cellsBuilt
        if sig ~= selSig then
            selSig = sig
            local reach = range * 1.35
            local list = {}
            for cx = math.floor((origin.X - reach) / CELL), math.floor((origin.X + reach) / CELL) do
                for cz = math.floor((origin.Z - reach) / CELL), math.floor((origin.Z + reach) / CELL) do
                    local dx, dz = (cx + 0.5) * CELL - origin.X, (cz + 0.5) * CELL - origin.Z
                    local d = math.sqrt(dx * dx + dz * dz)
                    if d < reach + CELL * 0.7 then list[#list + 1] = { cx, cz, d } end
                end
            end
            table.sort(list, function(a, b) return a[3] < b[3] end)
            local used, shown, nextBuild = 0, {}, nil
            for _, e in ipairs(list) do
                local key = e[1] .. "," .. e[2]
                local c = cells[key]
                if c then
                    if used + c.n <= BUDGET then shown[key] = true; used = used + c.n end
                elseif not nextBuild then nextBuild = e end
            end
            for key, c in pairs(cells) do
                local want = shown[key] == true
                if want and not c.shown then c.folder.Parent = M.vp; c.shown = true
                elseif not want and c.shown then c.folder.Parent = nil; c.shown = false end
            end
            if nextBuild then M.pending = nextBuild end
        end
        if M.pending and not building then
            local e = M.pending
            M.pending = nil
            building = true
            task.spawn(function()
                local ok, err = pcall(buildCell, e[1], e[2], origin.Y)
                if not ok then cells[e[1] .. "," .. e[2]] = { folder = Instance.new("Folder"), n = 0, built = true, shown = false }; warn("EXORA map: " .. tostring(err)) end
                building = false
                selSig = nil   -- re-select: the new cell may be showable now
            end)
        end
        -- 3D camera: behind the player, pitched down by `tilt`, always facing where you look.
        -- A ViewportFrame redraws all its parts whenever the camera changes, so only move it for a real change.
        if M.lo and (origin - M.lo).Magnitude < 1.5 and look:Dot(M.ll) > 0.9995 and M.lr == range and M.lt == tilt then return end
        M.lo, M.ll, M.lr, M.lt = origin, look, range, tilt
        local pitch = math.rad(tilt)
        local D = range * 2.9
        M.cf = CFrame.lookAt(origin + Vector3.new(0, math.sin(pitch) * D, 0) - look * (math.cos(pitch) * D), origin)
        M.cam.CFrame = M.cf
    end

    -- world position -> offset from the centre of the radar (fractions of its size), 3D when the map is on
    local function projectDot(P, origin, look, right, range, r, mapOn)
        local sx, sy
        if mapOn then
            local v = M.cf:PointToObjectSpace(P)
            local z = -v.Z
            if z > 1 then sx, sy = v.X / (z * TANH) * 0.5, -v.Y / (z * TANH) * 0.5
            else sx, sy = v.X, -v.Y + 0.001 end   -- behind the lens: pin to the edge
            local rr = math.sqrt(sx * sx + sy * sy)
            if rr > 0.455 then sx, sy = sx / rr * 0.455, sy / rr * 0.455 end
            return sx, sy
        end
        local d = P - origin
        local x, y = d:Dot(right), d:Dot(look)
        local len = math.sqrt(x * x + y * y)
        if len > range then x, y = x / len * range, y / len * range end
        return x / range * (r - 6) / (r * 2), -y / range * (r - 6) / (r * 2)
    end

    local function radarStep(now)
        if not OV then return end
        rad.state = nil
        local on = rad:get("Active Indicator") and F.gate(rad) and not F.suspended()
        if not on then R.fr.Visible = false; return end
        rad.state = "ACTIVE"
        local r = 40 + (rad:get("Indicator Size") or 50) * 0.9
        local op = (rad:get("Indicator Opacity") or 70) / 100
        R.fr.Visible = true
        R.fr.Size = UDim2.fromOffset(r * 2, r * 2)
        OV.at(R.win, workspace.CurrentCamera.ViewportSize.X - r * 2 - 16, 120)
        R.fr.BackgroundTransparency = 1 - op * 0.94
        local showH = rad:get("Bind Hint")
        R.hint.Visible = showH and true or false
        if showH then R.hint.Text = "radar  " .. tostring(rad:get("Activation Key")) end
        local range = math.max(50, rad:get("Radar Range") or 250)
        local my = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        local origin = my and my.Position or cam.CFrame.Position
        local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
        look = look.Magnitude > 1e-3 and look.Unit or Vector3.new(0, 0, -1)
        local right = Vector3.new(-look.Z, 0, look.X)
        local mapOn = rad:get("Show Map") and true or false
        if mapOn then updateMap(origin, look, range, op, math.clamp(rad:get("Map Tilt") or 55, 25, 85))
        elseif M.vp.Visible then M.vp.Visible, M.dim.Visible = false, false end
        for _, f in ipairs(R.flat) do f.Visible = not mapOn end
        local n = 0
        local tgtModel = F.target and F.target.model
        for _, p in ipairs(Players:GetPlayers()) do
            local root = p ~= lp and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if root and n < #R.dots then
                local sx, sy = projectDot(root.Position, origin, look, right, range, r, mapOn)
                n = n + 1
                local dot = R.dots[n]
                local isT = rad:get("Target Indicator") and tgtModel == p.Character
                dot.Position = UDim2.fromScale(0.5 + sx, 0.5 + sy)
                local sz = isT and 9 or 6
                dot.Size = UDim2.fromOffset(sz, sz)
                dot.BackgroundColor3 = isT and OV.col("purple") or (p.Team and p.TeamColor.Color or Color3.fromRGB(236, 236, 240))
                dot.BackgroundTransparency = 0
                dot.Visible = true
            end
        end
        for i = n + 1, #R.dots do if R.dots[i].Visible then R.dots[i].Visible = false end end
    end

    local acc = 0
    track(RunService.RenderStepped:Connect(function(dt)
        cam = workspace.CurrentCamera
        -- target bracket follows the head every frame (cheap: one projection)
        if R.hl then
            local show = (aim:get("Target Highlight") and aim.state and aim.state:sub(1, 6) == "LOCKED") or (trig:get("Target Highlight") and trig.state == "FIRING")
                or (tgt:get("Target Highlight") and F.target)
            if show and F.target and F.target.head.Parent then
                local s, on2 = cam:WorldToViewportPoint(F.target.head.Position)
                if on2 and s.Z > 0 then R.hl.Position, R.hl.Visible = UDim2.fromOffset(s.X, s.Y), true else R.hl.Visible = false end
            else R.hl.Visible = false end
        end
        acc = acc + dt
        -- overlay refresh (radar / HUD / 3D map): "Use Adaptive Refresh" lets the Refresh Limit slider set it, else 20 Hz
        local iv = 0.05
        if Values["Settings/Interface/Use Adaptive Refresh"] then iv = 1 / math.clamp(Values["Settings/Interface/Refresh Limit"] or 60, 15, 240) end
        if Values["Settings/Interface/Reduce Background Work"] then iv = math.max(iv, 0.12) end
        if acc < iv then return end
        acc = 0
        if Values["Settings/Interface/Limit Idle Updates"] and F.unfocused then return end
        local now = os.clock()
        pcall(radarStep, now)
        pes.state = Values["Visuals/Players/Bounding Boxes"] and (F.gate(pes) and "ACTIVE" or "idle") or nil
        mov.state = (Values["Controls/Movement/Jump Assistance"] or Values["Controls/Movement/Strafe Assistance"] or Values["Controls/Movement/Keep Direction"])
            and (F.active(mov, true) and "ACTIVE" or "idle") or nil
        bnd.state = F.suspended() and "SUSPENDED" or nil
        pcall(hudUpdate, now)
    end))
    track(UIS.WindowFocused:Connect(function() F.unfocused = false end))
    track(UIS.WindowFocusReleased:Connect(function() F.unfocused = true end))
end)()

-- ===================== FEATURES: movement / exploits / automation / watermark =====================
;(function()
    local Players = game:GetService("Players")
    local lp = Players.LocalPlayer
    local cam = workspace.CurrentCamera
    local F = ENV.EXORA._f
    local E, M, A = "Exploits/Misc/", "Controls/Movement/", "Exploits/Automation/"
    local GuiService = game:GetService("GuiService")
    local TeleportService = game:GetService("TeleportService")

    local function char()
        local ch = lp.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local root = ch and ch:FindFirstChild("HumanoidRootPart")
        return ch, hum, root
    end
    local function down(k) return UIS:IsKeyDown(k) and not UIS:GetFocusedTextBox() end

    -- values that are only forced once the user moved the slider away from the game's own value
    local touched = {}
    for _, k in ipairs({ "Walk Speed", "Jump Power", "Field Of View" }) do
        ENV.EXORA.OnChanged(E .. k, function() touched[k] = true end)
    end
    local base = { ws = nil, jp = nil, hum = nil }
    local function rememberBase(hum)
        if base.hum ~= hum then base.hum, base.ws, base.jp = hum, hum.WalkSpeed, hum.JumpPower end
    end
    -- sliders restored from the config already differ from the defaults, so they count as "moved" right away
    for k, d in pairs({ ["Walk Speed"] = 16, ["Jump Power"] = 50, ["Field Of View"] = 70 }) do
        if Values[E .. k] ~= nil and Values[E .. k] ~= d then touched[k] = true end
    end
    local ENF = {}   -- values the game must not be allowed to reset
    local function hookHum(hum)
        if ENF.hum == hum then return end
        ENF.hum = hum
        if ENF.c1 then ENF.c1:Disconnect(); ENF.c2:Disconnect() end
        -- the reset is deferred on purpose: Boom Hood's Animate script re-checks the speed in a loop, and
        -- writing back inside its own change event makes that loop run into "Script timeout"
        ENF.pw, ENF.pj = false, false
        ENF.c1 = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            if ENF.ws and hum.WalkSpeed ~= ENF.ws and not ENF.pw then
                ENF.pw = true
                task.defer(function() ENF.pw = false; local w = ENF.ws; if w and hum.WalkSpeed ~= w then hum.WalkSpeed = w end end)
            end
        end)
        ENF.c2 = hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
            if ENF.jp and hum.JumpPower ~= ENF.jp and not ENF.pj then
                ENF.pj = true
                task.defer(function() ENF.pj = false; local j = ENF.jp; if j and hum.JumpPower ~= j then hum.JumpPower = j end end)
            end
        end)
    end
    track({ Disconnect = function() ENF.ws, ENF.jp = nil, nil; if ENF.c1 then ENF.c1:Disconnect(); ENF.c2:Disconnect() end end })

    -- ---------- movement assists (Controls/Movement) + walk speed / jump power ----------
    local lastDir, lastMoveAt, moveStart, wasMoving = nil, 0, 0, false
    local mvAcc = 0
    local function moveStep(kind, dt)
        local ch, hum, root = char()
        if not (hum and root) then return end
        rememberBase(hum)
        local now = os.clock()
        local assist = F.active(F.mov, true) and not F.suspended()
        local jumpA, strafeA, keepA = Values[M .. "Jump Assistance"], Values[M .. "Strafe Assistance"], Values[M .. "Keep Direction"]
        local sStart, sStop = Values[M .. "Smooth Start"], Values[M .. "Smooth Stop"]
        local sync = Values[M .. "Sync With Input"]
        if sync and kind == "hb" or (not sync) and kind == "rs" then return end
        if Values[M .. "Adaptive Intervals"] then
            mvAcc = mvAcc + dt
            local speed = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
            if mvAcc < (speed.Magnitude > 20 and 1 / 90 or 1 / 40) then return end
            mvAcc = 0
        end
        local str = (Values[M .. "Assist Strength"] or 35) / 100 * F.mods(F.mov)
        local moving = hum.MoveDirection.Magnitude > 0.1
        local grounded = hum.FloorMaterial ~= Enum.Material.Air

        if assist and jumpA and down(Enum.KeyCode.Space) and grounded then hum.Jump = true end

        if assist and strafeA and not grounded then
            local side = (down(Enum.KeyCode.D) and 1 or 0) - (down(Enum.KeyCode.A) and 1 or 0)
            if side ~= 0 then
                local right = cam.CFrame.RightVector * Vector3.new(1, 0, 1)
                if right.Magnitude > 0.01 then
                    root.AssemblyLinearVelocity = root.AssemblyLinearVelocity + right.Unit * side * str * 60 * dt
                end
            end
        end

        if moving then lastDir, lastMoveAt = hum.MoveDirection, now end
        if not moving and wasMoving then moveStart = now end
        if moving and not wasMoving then moveStart = now end
        wasMoving = moving

        -- keep direction / smooth stop: keep walking the last direction briefly after the keys are released
        if assist and (keepA or sStop) and not moving and lastDir then
            local dur = (keepA and (0.2 + str * 0.4) or 0) + (sStop and 0.25 or 0)
            if not Values[M .. "Respect Manual Input"] then dur = dur * 2 end
            local el = now - lastMoveAt
            if el < dur then hum:Move(lastDir, false) end
        end

        -- walk speed: exploit slider + smooth start / stop ramps
        -- (Boom Hood resets both ~100x/s, so the wanted value is enforced from a property-changed hook as well)
        local want
        if touched["Walk Speed"] then want = Values[E .. "Walk Speed"] else want = base.ws end
        local wsWant
        if want then
            local f = 1
            if assist and sStart and moving then f = 0.35 + 0.65 * math.min(1, (now - moveStart) / (0.25 / math.max(str, 0.3))) end
            if assist and sStop and not moving and lastDir then f = math.max(0, 1 - (now - lastMoveAt) / 0.25) end
            if touched["Walk Speed"] or f ~= 1 or base.forced then
                base.forced = touched["Walk Speed"] or f ~= 1
                wsWant = want * f
            end
        end
        ENF.ws = wsWant
        if wsWant and math.abs(hum.WalkSpeed - wsWant) > 0.05 then hum.WalkSpeed = wsWant end
        if touched["Jump Power"] then
            ENF.jp = Values[E .. "Jump Power"]
            if hum.UseJumpPower == false then hum.UseJumpPower = true end
            if hum.JumpPower ~= ENF.jp then hum.JumpPower = ENF.jp end
        elseif ENF.jp then
            ENF.jp = nil
            if base.jp then hum.JumpPower = base.jp end
        end
        hookHum(hum)
    end
    track(RunService.Heartbeat:Connect(function(dt) local ok, e = pcall(moveStep, "hb", dt); if not ok then warn("EXORA move: " .. tostring(e)) end end))
    track(RunService.RenderStepped:Connect(function(dt)
        cam = workspace.CurrentCamera
        if touched["Field Of View"] then
            local fv = Values[E .. "Field Of View"]
            if cam.FieldOfView ~= fv then cam.FieldOfView = fv end
        end
        local ok, e = pcall(moveStep, "rs", dt); if not ok then warn("EXORA move: " .. tostring(e)) end
    end))

    -- ---------- noclip / fly / click teleport ----------
    local flyPaused, noclipPaused, flyWas = false, false, false
    local ncParts, ncAt, ncOrig = {}, 0, {}
    track(RunService.Stepped:Connect(function()
        local ch = lp.Character
        if Values[E .. "Noclip"] and not noclipPaused and ch then
            if os.clock() - ncAt > 1 then
                ncAt = os.clock(); ncParts = {}
                for _, d in ipairs(ch:GetDescendants()) do if d:IsA("BasePart") then ncParts[#ncParts + 1] = d end end
            end
            for _, p in ipairs(ncParts) do
                if p.CanCollide then ncOrig[p] = true; p.CanCollide = false end
            end
        elseif next(ncOrig) then
            for p in pairs(ncOrig) do if p.Parent and p.Name ~= "HumanoidRootPart" then pcall(function() p.CanCollide = true end) end end
            ncOrig = {}
        end
    end))
    track(RunService.Heartbeat:Connect(function()
        local ch, hum, root = char()
        if not (hum and root) then return end
        if Values[E .. "Fly"] and not flyPaused then
            flyWas = true
            hum.PlatformStand = true
            local cf, dir = cam.CFrame, Vector3.zero
            if down(Enum.KeyCode.W) then dir = dir + cf.LookVector end
            if down(Enum.KeyCode.S) then dir = dir - cf.LookVector end
            if down(Enum.KeyCode.D) then dir = dir + cf.RightVector end
            if down(Enum.KeyCode.A) then dir = dir - cf.RightVector end
            if down(Enum.KeyCode.Space) then dir = dir + Vector3.yAxis end
            if down(Enum.KeyCode.LeftControl) then dir = dir - Vector3.yAxis end
            local sp = Values[E .. "Fly Speed"] or 50
            root.AssemblyLinearVelocity = dir.Magnitude > 0 and dir.Unit * sp or Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z) + Vector3.new(0, 0, 1e-4))
        elseif flyWas then
            flyWas = false
            hum.PlatformStand = false
        end
    end))
    track(UIS.InputBegan:Connect(function(i, gpe)
        if UIS:GetFocusedTextBox() then return end
        if i.UserInputType == Enum.UserInputType.Keyboard then
            local n = i.KeyCode.Name
            if Values[E .. "Fly"] and n == Values[E .. "Fly Key"] and (Values[E .. "Fly Key Mode"] or "Toggle") == "Toggle" then flyPaused = not flyPaused end
            if Values[E .. "Noclip"] and n == Values[E .. "Noclip Key"] and (Values[E .. "Noclip Key Mode"] or "Toggle") == "Toggle" then noclipPaused = not noclipPaused end
        elseif i.UserInputType == Enum.UserInputType.MouseButton1 and not gpe and Values[E .. "Click Teleport"] and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
            local _, _, root = char()
            if root then
                local loc = UIS:GetMouseLocation()
                local ray = cam:ViewportPointToRay(loc.X, loc.Y)
                local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.FilterDescendantsInstances = { lp.Character }
                local res = workspace:Raycast(ray.Origin, ray.Direction * 5000, p)
                if res then root.CFrame = CFrame.new(res.Position + Vector3.new(0, 3, 0)) end
            end
        end
    end))
    -- Hold: active only while the key is down. Always: the key is ignored. (Toggle is handled by the key press above.)
    track(RunService.Heartbeat:Connect(function()
        local fm = Values[E .. "Fly Key Mode"] or "Toggle"
        if fm == "Hold" then flyPaused = not F.down(Values[E .. "Fly Key"]) elseif fm == "Always" then flyPaused = false end
        local nm = Values[E .. "Noclip Key Mode"] or "Toggle"
        if nm == "Hold" then noclipPaused = not F.down(Values[E .. "Noclip Key"]) elseif nm == "Always" then noclipPaused = false end
    end))
    ENV.EXORA.OnChanged(E .. "Fly", function(v) if v then flyPaused = false end end)
    ENV.EXORA.OnChanged(E .. "Noclip", function(v) if v then noclipPaused = false end end)
    function F.exState(n)   -- is the toggle on AND not paused with its key? (Keybinds window)
        if n == "Fly" then return Values[E .. "Fly"] and not flyPaused end
        return Values[E .. "Noclip"] and not noclipPaused
    end

    -- ---------- anti afk / fast respawn / zoom / fog ----------
    track(lp.Idled:Connect(function()
        if not Values[E .. "Anti AFK"] then return end
        pcall(function()
            local VU = game:GetService("VirtualUser")
            VU:CaptureController(); VU:ClickButton2(Vector2.new())
        end)
    end))
    local warnedResp = false
    local function hookDeath(ch)
        local hum = ch:WaitForChild("Humanoid", 10)
        if not hum then return end
        track(hum.Died:Connect(function()   -- tracked, so Unload disconnects it (reloading the menu no longer stacks listeners)
            if not Values[E .. "Fast Respawn"] then return end
            local ok = pcall(function() lp:LoadCharacter() end)   -- server-authoritative in most games
            if not ok and not warnedResp then warnedResp = true; warn("EXORA: Fast Respawn - this game does not allow client-side respawn") end
        end))
    end
    if lp.Character then task.spawn(hookDeath, lp.Character) end
    track(lp.CharacterAdded:Connect(hookDeath))

    local zoomOrig = { max = lp.CameraMaxZoomDistance, min = lp.CameraMinZoomDistance }
    local fogOrig, fogOn = nil, false
    local slow = 0
    track(RunService.Heartbeat:Connect(function(dt)
        slow = slow + dt
        if slow < 0.5 then return end
        slow = 0
        if Values[E .. "Infinite Zoom"] then
            lp.CameraMaxZoomDistance = 1e6; lp.CameraMinZoomDistance = 0.5
        elseif lp.CameraMaxZoomDistance == 1e6 then
            lp.CameraMaxZoomDistance, lp.CameraMinZoomDistance = zoomOrig.max, zoomOrig.min
        end
        if Values[E .. "No Fog"] then
            if not fogOn then
                fogOn = true
                fogOrig = { s = Lighting.FogStart, e = Lighting.FogEnd, atm = {} }
                for _, a in ipairs(Lighting:GetChildren()) do if a:IsA("Atmosphere") then fogOrig.atm[a] = a.Density end end
            end
            Lighting.FogStart, Lighting.FogEnd = 1e6, 1e6
            for a in pairs(fogOrig.atm) do if a.Parent then a.Density = 0 end end
        elseif fogOn then
            fogOn = false
            Lighting.FogStart, Lighting.FogEnd = fogOrig.s, fogOrig.e
            for a, d in pairs(fogOrig.atm) do if a.Parent then a.Density = d end end
        end
    end))

    -- ---------- Visuals / Lighting: world time, atmosphere, ambient, colour grading, aspect ratio, custom crosshair ----------
    -- Plain property writes. Every value is remembered the first time it is changed and put back when its toggle goes off / on Unload.
    do
        local LT = "Visuals/Lighting/"
        local function v(k) return Values[LT .. k] end
        local function col(k) return colorFrom(v(k), COLORS.White) end
        local saved = {}
        local function put(obj, prop, val)
            local s = saved[obj]; if not s then s = {}; saved[obj] = s end
            if s[prop] == nil then s[prop] = obj[prop] end
            if obj[prop] ~= val then obj[prop] = val end
        end
        local function back(obj, prop)
            local s = saved[obj]
            if s and s[prop] ~= nil then pcall(function() obj[prop] = s[prop] end); s[prop] = nil end
        end
        local ownAtm, cc
        local function ensureCC()
            if not cc or not cc.Parent then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "ExoraGrade"; cc.Enabled = false; cc.Parent = Lighting end
            return cc
        end

        local acc = 0
        local function apply()
            -- world time
            if v("World Time") then put(Lighting, "ClockTime", v("Time Of Day") or 14) else back(Lighting, "ClockTime") end
            -- ambient
            if v("Ambient") then put(Lighting, "Ambient", col("Ambient Color")); put(Lighting, "OutdoorAmbient", col("Outdoor Color"))
            else back(Lighting, "Ambient"); back(Lighting, "OutdoorAmbient") end
            -- atmosphere (reuses the game's own one when it has one, otherwise adds ours)
            if v("Atmosphere") then
                local a = Lighting:FindFirstChildOfClass("Atmosphere")
                if not a then ownAtm = Instance.new("Atmosphere"); ownAtm.Parent = Lighting; a = ownAtm end
                put(a, "Color", col("Atmosphere Color")); put(a, "Decay", col("Atmosphere Decay"))
                put(a, "Haze", (v("Haze") or 10) / 10); put(a, "Glare", (v("Glare") or 100) / 10)
                put(a, "Offset", (v("Offset") or 0) / 100); put(a, "Density", (v("Density") or 35) / 100)
            else
                for o in pairs(saved) do if o.ClassName == "Atmosphere" then for _, p in ipairs({ "Color", "Decay", "Haze", "Glare", "Offset", "Density" }) do back(o, p) end end end
                if ownAtm then pcall(ownAtm.Destroy, ownAtm); ownAtm = nil end
            end
            -- colour grading: our own ColorCorrection effect
            local sat, con, tint = v("Saturation"), v("Contrast"), v("Color Tint")
            if sat or con or tint then
                local c = ensureCC()
                c.Enabled = true
                c.Saturation = sat and (v("Saturation Amount") or 10) / 100 or 0
                c.Contrast = con and (v("Contrast Amount") or 5) / 100 or 0
                c.TintColor = tint and col("Tint Color") or COLORS.White
            elseif cc then cc.Enabled = false end
        end
        track(RunService.Heartbeat:Connect(function(dt)
            acc = acc + dt
            if acc < 0.1 then return end
            acc = 0
            local ok, e = pcall(apply); if not ok then warn("EXORA lighting: " .. tostring(e)) end
        end))

        -- aspect ratio: squash the camera vertically (after the camera scripts and the aimbot ran)
        pcall(function()
            RunService:BindToRenderStep("ExoraAspect", Enum.RenderPriority.Camera.Value + 2, function()
                if not v("Aspect Ratio") then return end
                local c = workspace.CurrentCamera
                local r = (v("Aspect Value") or 80) / 100
                c.CFrame = c.CFrame * CFrame.new(0, 0, 0, 1, 0, 0, 0, r, 0, 0, 0, 1)
            end)
        end)

        -- custom crosshair: four lines round the cursor (or the screen centre in shift-lock)
        local lines = {}
        if Drawing then
            for i = 1, 4 do
                local ok, l = pcall(Drawing.new, "Line")
                if ok and l then l.Visible = false; lines[i] = l end
            end
        end
        local ang = 0
        track(RunService.RenderStepped:Connect(function(dt)
            if #lines < 4 then return end
            local show = v("Custom Crosshair") and not (ENV.EXORA and ENV.EXORA.IsVisible and ENV.EXORA.IsVisible())
            if not show then for i = 1, 4 do lines[i].Visible = false end return end
            if v("Crosshair Spin") then ang = ang + (v("Spin Speed") or 15) / 100 * 6 * dt end
            local p = UIS:GetMouseLocation()
            local size, gap, th, c = v("Crosshair Size") or 8, v("Crosshair Gap") or 4, v("Crosshair Thickness") or 2, col("Crosshair Color")
            for i = 1, 4 do
                local a = ang + (i - 1) * math.pi / 2
                local dx, dy = math.cos(a), math.sin(a)
                local l = lines[i]
                l.From = Vector2.new(p.X + dx * gap, p.Y + dy * gap)
                l.To = Vector2.new(p.X + dx * (gap + size), p.Y + dy * (gap + size))
                l.Color, l.Thickness, l.Visible = c, th, true
            end
        end))

        track({ Disconnect = function()
            pcall(function() RunService:UnbindFromRenderStep("ExoraAspect") end)
            for o, props in pairs(saved) do for p in pairs(props) do back(o, p) end end
            if ownAtm then pcall(ownAtm.Destroy, ownAtm) end
            if cc then pcall(cc.Destroy, cc) end
            for _, l in ipairs(lines) do pcall(function() l.Visible = false; l:Remove() end) end
        end })
    end

    -- ---------- Visuals / Players: the player ESP ----------
    -- Same layout as the reference: the box is measured from the upper torso (6 studs tall, 4 wide), box = thin Square over a thick dark
    -- Square, health / armor bars are filled Squares beside it, text is Drawing text. 
    -- highlight = a Highlight, material = neon / forcefield on the parts, tool icon = an ImageLabel.
    -- Speed (measured: it used to cost ~1.4 ms a frame with 20 players in view and a 13-16 ms hitch every second):
    --   * settings / colours are read 10 times a second, not every frame; the player list is kept by events;
    --   * every Drawing property is written only when it changed, drawings are created when first needed;
    --   * per player the character parts, status, tool and armour objects are cached;
    --   * far players are redrawn every 2nd / 4th frame (the drawings simply stay where they were in between);
    --   * the 3D layers (highlight / material): the part list is rebuilt only when the character gets new parts, applying is
    --     spread over frames (a few players per frame, each again after 2.5-3.5 s), unchanged properties are not written, and only the
    --     nearest "3D Players Limit" players show them (the others are hidden, not destroyed).
    do
        local PL = "Visuals/Players/"
        local KEYS = setmetatable({}, { __index = function(t, k) local s = PL .. k; rawset(t, k, s); return s end })
        local function v(k) return Values[KEYS[k]] end
        local FONTN = { UI = 0, System = 1, Plex = 2, Monospace = 3 }
        if not Drawing then warn("EXORA ESP: this executor has no Drawing library") end

        local gui = Instance.new("ScreenGui")
        gui.Name = "ExoraEsp"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 30
        gui.Parent = (gethui and gethui()) or lp:WaitForChild("PlayerGui")
        local folder = Instance.new("Folder"); folder.Name = "ExoraEsp"; folder.Parent = workspace
        local objs, origMat = {}, {}
        local list = {}   -- the other players (PlayerAdded / PlayerRemoving keep it: no GetPlayers() table every frame)

        -- a Drawing is kept as { d = the Drawing, c = what was last written }: a property is written only when the value really changes
        -- (property writes on Drawings are slow)
        local function S(w, k, val)
            local c = w.c
            if c[k] ~= val then c[k] = val; w.d[k] = val end
        end
        local function mkDrawing(class, props)
            if not Drawing then return nil end
            local ok, d = pcall(Drawing.new, class)
            if not ok or not d then return nil end
            local c = {}
            for k, x in pairs(props or {}) do pcall(function() d[k] = x end); c[k] = x end
            pcall(function() d.Visible = false end); c.Visible = false
            return { d = d, c = c }
        end
        local SPEC = {   -- how each drawing is created the first time it is needed
            box = { "Square", { Filled = false, Thickness = 1, ZIndex = 3 } }, boxOut = { "Square", { Filled = false, Thickness = 3, ZIndex = 2 } },
            name = { "Text", { Center = true, Outline = true } },
            hpOut = { "Square", { Filled = true, Thickness = 3, ZIndex = 2 } }, hpFill = { "Square", { Filled = true, Thickness = 1, ZIndex = 3 } },
            arOut = { "Square", { Filled = true, Thickness = 3, ZIndex = 2 } }, arFill = { "Square", { Filled = true, Thickness = 1, ZIndex = 3 } },
            img = { "Square", { Filled = true, Thickness = 1, ZIndex = 1 } }, glow = { "Square", { Filled = false, Thickness = 5, ZIndex = 1 } },
            hpTxt = { "Text", { Outline = true } }, tool = { "Text", { Center = true, Outline = true } },
            dist = { "Text", { Center = true, Outline = true } },
            c1={"Line",{Thickness=3,ZIndex=2}},c2={"Line",{Thickness=3,ZIndex=2}},c3={"Line",{Thickness=3,ZIndex=2}},c4={"Line",{Thickness=3,ZIndex=2}},
            c5={"Line",{Thickness=3,ZIndex=2}},c6={"Line",{Thickness=3,ZIndex=2}},c7={"Line",{Thickness=3,ZIndex=2}},c8={"Line",{Thickness=3,ZIndex=2}},
            c9={"Line",{Thickness=1,ZIndex=3}},c10={"Line",{Thickness=1,ZIndex=3}},c11={"Line",{Thickness=1,ZIndex=3}},c12={"Line",{Thickness=1,ZIndex=3}},
            c13={"Line",{Thickness=1,ZIndex=3}},c14={"Line",{Thickness=1,ZIndex=3}},c15={"Line",{Thickness=1,ZIndex=3}},c16={"Line",{Thickness=1,ZIndex=3}},
            tracer={"Line",{Thickness=1,ZIndex=1}},tracerOut={"Line",{Thickness=3,ZIndex=0}},
            headDot={"Circle",{Filled=true,NumSides=16,Radius=4,ZIndex=4}},headDotOut={"Circle",{Filled=true,NumSides=16,Radius=6,ZIndex=3}},
            sk1={"Line",{Thickness=1,ZIndex=2}},sk2={"Line",{Thickness=1,ZIndex=2}},sk3={"Line",{Thickness=1,ZIndex=2}},
            sk4={"Line",{Thickness=1,ZIndex=2}},sk5={"Line",{Thickness=1,ZIndex=2}},sk6={"Line",{Thickness=1,ZIndex=2}},
            sk7={"Line",{Thickness=1,ZIndex=2}},sk8={"Line",{Thickness=1,ZIndex=2}},sk9={"Line",{Thickness=1,ZIndex=2}},
            sk1o={"Line",{Thickness=3,ZIndex=1}},sk2o={"Line",{Thickness=3,ZIndex=1}},sk3o={"Line",{Thickness=3,ZIndex=1}},
            sk4o={"Line",{Thickness=3,ZIndex=1}},sk5o={"Line",{Thickness=3,ZIndex=1}},sk6o={"Line",{Thickness=3,ZIndex=1}},
            sk7o={"Line",{Thickness=3,ZIndex=1}},sk8o={"Line",{Thickness=3,ZIndex=1}},sk9o={"Line",{Thickness=3,ZIndex=1}},
        }
        local function dr(o, key)
            local w = o.d[key]
            if w == nil then
                local sp = SPEC[key]
                if sp then w = mkDrawing(sp[1], sp[2]) else w = mkDrawing("Square", { Filled = true, Thickness = 1, ZIndex = (key:sub(1, 1) == "i") and 1 or 4 }) end   -- gradient slices
                o.d[key] = w or false
            end
            return w or nil
        end
        local function off(o, key) local w = o.d[key]; if w then S(w, "Visible", false) end end
        local function offAll(o) for _, w in pairs(o.d) do if w then S(w, "Visible", false) end end end

        local function status(p) return (STATUS.get(p)) end   -- your list / friends / teams (Targeting > Players)
        -- the armour ValueObjects are looked up once (again every 2 s while missing); only .Value is read per frame
        local function armorOf(o, ch, now)
            local a = o.armV
            if a == nil or (a and not a.Parent) or (a == false and now - (o.armAt or 0) > 2) then
                o.armAt = now
                local b = ch:FindFirstChild("BodyEffects")
                local x = (b and b:FindFirstChild("Armor")) or ch:FindFirstChild("Armor")
                a = (x and x:IsA("ValueBase")) and x or false
                o.armV = a
                local m = b and b:FindFirstChild("MaxArmor")
                o.armM = (m and m:IsA("ValueBase")) and m or false
            end
            local val = a and a.Value or ch:GetAttribute("Armor")
            local mx = (o.armM and o.armM.Value) or ch:GetAttribute("MaxArmor") or 200
            return tonumber(val), tonumber(mx) or 200
        end
        -- K.O / Dead flags (BodyEffects ValueObjects, looked up once per character): a change means the body was swapped, re-scan at once
        local function downedOf(o, ch, now)
            local k, d = o.koV, o.deV
            if k == nil or (k and not k.Parent) or (k == false and now - (o.koAt or 0) > 2) then
                o.koAt = now
                local b = ch:FindFirstChild("BodyEffects")
                k = b and b:FindFirstChild("K.O") or false
                d = b and b:FindFirstChild("Dead") or false
                o.koV, o.deV = k, d
            end
            return ((k and k.Value == true) or (d and d.Value == true)) and true or false
        end
        -- only the parts you can actually see: skips the game's invisible helpers (Hitbox, RagdollCollision hulls, "...Fake" limbs)
        local function bodyPart(d)
            if not d:IsA("BasePart") or d.Name == "HumanoidRootPart" or d.Name == "Hitbox" then return false end
            local t = d.Transparency
            local m = origMat[d]
            if m then
                -- the Material layer overwrites the transparency; a value that is not the one it wrote was set by the game
                -- (it hides the old limbs of a knocked-out player), and that is the real one
                if m[4] ~= nil and t ~= m[4] then m[3] = t end
                t = m[3]
            end
            if t >= 0.95 then return false end
            if d:FindFirstAncestor("RagdollCollision") then return false end
            return true
        end
        local function build(p)
            local o = { p = p, hpv = 1, d = {}, phase = math.random(0, 3) }
            o.icon = Instance.new("ImageLabel")
            o.icon.BackgroundTransparency, o.icon.Size, o.icon.Visible, o.icon.ScaleType = 1, UDim2.fromOffset(24, 24), false, Enum.ScaleType.Fit
            o.icon.Parent = gui
            o.hl = Instance.new("Highlight"); o.hl.Enabled = false; o.hl.Parent = folder
            objs[p] = o
            return o
        end
        local function hideDrawings(o)
            if o.shown == false then return end
            o.shown = false
            offAll(o)
            o.icon.Visible, o.iconVis = false, false
        end
        local function clear3d(o)
            o.char3, o.parts = nil, nil
            o.hlKey, o.matKey, o.vis3d = nil, nil, nil
            if o.dc then pcall(function() o.dc:Disconnect() end); o.dc = nil end
            o.hl.Enabled, o.hlOn = false, false
        end
        local function restoreMaterial(part)
            local m = origMat[part]; if not m then return end
            origMat[part] = nil
            pcall(function() part.Material, part.Color, part.Transparency = m[1], m[2], m[3] end)
        end
        local function restoreChar(o)
            if o.matChar then
                for part in pairs(origMat) do if part:IsDescendantOf(o.matChar) or not part.Parent then restoreMaterial(part) end end
                o.matChar = nil
            end
            o.matKey = nil
        end
        local function drop(p)
            local o = objs[p]; if not o then return end
            for _, w in pairs(o.d) do if w then pcall(function() w.d:Remove() end) end end
            clear3d(o); restoreChar(o); pcall(o.icon.Destroy, o.icon); pcall(o.hl.Destroy, o.hl)
            objs[p] = nil
        end
        for _, p in ipairs(Players:GetPlayers()) do if p ~= lp then list[#list + 1] = p end end
        track(Players.PlayerAdded:Connect(function(p) if p ~= lp then list[#list + 1] = p end end))
        track(Players.PlayerRemoving:Connect(function(p)
            for i = #list, 1, -1 do if list[i] == p then table.remove(list, i) end end
            drop(p)
        end))

        -- the visible body parts of a character: GetDescendants() is expensive, so it runs only when the character got new parts
        -- (DescendantAdded sets `dirty`), when it changed, and as a slow safety refresh
        local function scanParts(o, ch, now)
            local parts = {}
            for _, d in ipairs(ch:GetDescendants()) do if bodyPart(d) then parts[#parts + 1] = d end end
            o.parts, o.partsAt, o.dirty = parts, now, false
        end
        -- highlight / material of one player: runs only when the settings or the character changed (and now and then)
        local function apply3d(o, ch, c, cfg, now)
            if cfg.mat then   -- the part list is only needed by the material layer
                if not o.dc then o.dc = ch.DescendantAdded:Connect(function() o.dirty = true end) end
                if o.dirty or not o.parts or now - (o.partsAt or 0) > 2 then scanParts(o, ch, now) end
            end
            local parts = o.parts
            if cfg.hl then
                local key = tostring(c["Highlight Fill"]) .. "|" .. tostring(c["Highlight Outline"]) .. "|" .. tostring(cfg.hlTop)
                if o.hl.Adornee ~= ch or o.hlKey ~= key then
                    o.hlKey = key
                    o.hl.Adornee = ch
                    o.hl.FillColor, o.hl.FillTransparency = c["Highlight Fill"], 0.9
                    o.hl.OutlineColor, o.hl.OutlineTransparency = c["Highlight Outline"], 0.2
                    o.hl.DepthMode = cfg.hlTop and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
                end
            else o.hl.Enabled, o.hlOn, o.hlKey = false, false, nil end
            if cfg.mat then
                o.matChar = ch
                local key = tostring(c.Material) .. "|" .. cfg.matT .. "|" .. cfg.matType.Name
                -- the game may put its own material back (a hit flash, a re-dress): so it is also re-applied every 3 s
                if o.matKey ~= key or o.matN ~= #parts or now - (o.matAt or 0) > 3 then
                    o.matKey, o.matN, o.matAt = key, #parts, now
                    for _, d in ipairs(parts) do
                        local cur = d.Transparency
                        local m = origMat[d]
                        if not m then m = { d.Material, d.Color, cur }; origMat[d] = m
                        elseif m[4] ~= nil and cur ~= m[4] then m[3] = cur end   -- changed by the game since our last write
                        if m[3] < 0.95 then   -- a limb the game keeps hidden stays hidden
                            d.Material, d.Color, d.Transparency = cfg.matType, c.Material, cfg.matT
                            m[4] = cfg.matT
                        end
                    end
                end
            else restoreChar(o) end
        end
        -- only the nearest players show the highlight (the rest is hidden, not destroyed: no churn when they come close again)
        local function show3d(o, on, cfg)
            local hlOn = (on and cfg.hl) and true or false
            if o.hlOn ~= hlOn then o.hlOn = hlOn; o.hl.Enabled = hlOn end
        end

        -- a bar with a gradient: n slices from the gradient colour (top) to the bar colour (bottom)
        local NS = 4
        local function slices(o, pre, x, y, w, h, c1, c2, op)
            for i = 1, NS do
                local s = dr(o, pre .. i)
                if s then
                    S(s, "Position", Vector2.new(x, y + h * (i - 1) / NS)); S(s, "Size", Vector2.new(w, h / NS + 0.5))
                    S(s, "Color", c1:Lerp(c2, (i - 0.5) / NS)); S(s, "Transparency", op or 1); S(s, "Visible", true)
                end
            end
        end
        local function offSlices(o, pre) for i = 1, NS do off(o, pre .. i) end end

        -- colours per status, built from the picked values (colorFrom is memoised)
        local NAMES = { "Box", "Name", "Image", "Material", "Tool Text", "Tool Icon", "Highlight Fill", "Highlight Outline", "Armor", "Health", "Health Text" }
        local PRE = { enemy = "Enemy ", friendly = "Friendly ", neutral = "" }
        local COLKEY = {}
        for st, pre in pairs(PRE) do COLKEY[st] = {}; for _, n in ipairs(NAMES) do COLKEY[st][n] = pre .. n .. " Color" end end
        local SC = { enemy = {}, friendly = {}, neutral = {} }
        local cfg = {}
        local SIG = {}   -- per status: the raw colour strings the 3D layers depend on (cheap to build, changes only when a colour is picked)
        local cBoxOut, cHpOut, cArOut, cHpG, cArG
        local lastDt, wasOn = 1 / 60, false
        local nextCfg, nextRank, frameN = 0, 0, 0
        local near3, ranks = setmetatable({}, { __mode = "k" }), {}   -- near3[o] = true while the player is among the nearest "3D Players Limit"

        -- settings, read 10 times a second (a click on a toggle is still instant for the eye)
        local function readCfg()
            cfg.box, cfg.name, cfg.img, cfg.hp, cfg.ar, cfg.ht = v("Box"), v("Name"), v("Image"), v("Health Bar"), v("Armor Bar"), v("Health Text")
            cfg.toolT, cfg.toolI = v("Tool Text"), v("Tool Icon")
            cfg.hl, cfg.mat = v("Highlight"), v("Material")
            cfg.hlTop = v("Highlight Behind Walls") and true or false
            cfg.matType = (v("Material Type") == "forcefield") and Enum.Material.ForceField or Enum.Material.Neon
            cfg.matT = 1 - (v("Material Opacity") or 80) / 100
            cfg.mainFont, cfg.smallFont = FONTN[v("Main Font") or "Plex"] or 2, FONTN[v("Small Font") or "Plex"] or 2
            cfg.showF, cfg.showN, cfg.showE = v("Show Friendly"), v("Show Neutral"), v("Show Enemy")
            cfg.display, cfg.upper = v("Use Display Name"), v("Text Case") == "uppercase"
            cfg.hpGrad, cfg.arGrad, cfg.hideArm, cfg.hideFull, cfg.img3 = v("Health Gradient"), v("Armor Gradient"), v("Hide If No Armor"), v("Hide Text If Full"), v("Image Style") or "glow"
            cfg.imgOp = (v("Image Opacity") or 15) / 100
            cfg.max = v("Max Distance") or 0
            cfg.n3 = v("3D Players Limit") or 12
            cfg.tracer = v("Tracer"); cfg.tracerOrigin = v("Tracer Origin") or "Bottom"
            cfg.headDot = v("Head Dot"); cfg.skeleton = v("Skeleton"); cfg.skelOut = v("Skeleton Outline")
            cfg.boxOpacity = 1 - (v("Box Opacity") or 85) / 100
            cfg.nameOpacity = 1 - (v("Name Opacity") or 100) / 100
            cBoxOut, cHpOut, cArOut = colorFrom(v("Box Outline Color"), COLORS.Dark), colorFrom(v("Health Outline Color"), COLORS.Dark), colorFrom(v("Armor Outline Color"), COLORS.Dark)
            cHpG, cArG = colorFrom(v("Health Gradient Color"), COLORS.Ice), colorFrom(v("Armor Gradient Color"), COLORS.Ice)
            for st, t in pairs(SC) do for _, n in ipairs(NAMES) do t[n] = colorFrom(Values[KEYS[COLKEY[st][n]]]) end end
            local sigBase = table.concat({ tostring(cfg.hl), tostring(cfg.mat), tostring(cfg.hlTop), cfg.matType.Name, cfg.matT }, "|")
            for st in pairs(PRE) do
                local k = COLKEY[st]
                SIG[st] = sigBase .. st .. tostring(Values[KEYS[k["Highlight Fill"]]]) ..
                    tostring(Values[KEYS[k["Highlight Outline"]]]) .. tostring(Values[KEYS[k.Material]])
            end
        end

        local function frame(dt)
            cam = workspace.CurrentCamera
            if not v("ESP Enabled") then
                if wasOn then
                    wasOn = false
                    nextCfg = 0
                    for _, o in pairs(objs) do hideDrawings(o); clear3d(o); restoreChar(o) end
                end
                return
            end
            wasOn = true
            local now = os.clock()
            if now >= nextCfg then nextCfg = now + 0.1; readCfg() end
            frameN = frameN + 1
            local DRAW = Drawing ~= nil
            local camPos = cam.CFrame.Position
            local doRank = now >= nextRank
            if doRank then nextRank = now + 0.25; for i = #ranks, 1, -1 do ranks[i] = nil end end
            local budget = 3   -- 3D layers are (re)applied for at most this many players a frame

            for i = 1, #list do
                local p = list[i]
                local o = objs[p] or build(p)
                local ch = p.Character
                if ch ~= o.ch then o.ch, o.hum, o.root, o.up, o.armV, o.armM, o.tool, o.koV, o.deV, o.dn = ch, nil, nil, nil, nil, nil, nil, nil, nil, nil end
                if ch and not (o.root and o.root.Parent and o.hum and o.up) then
                    o.hum = ch:FindFirstChildOfClass("Humanoid")
                    o.root = ch:FindFirstChild("HumanoidRootPart")
                    o.up = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso") or o.root
                end
                local hum, root, up = o.hum, o.root, o.up
                if now >= (o.stAt or 0) then o.st = status(p); o.stAt = now + 0.25 end
                local st = o.st
                local show = (st == "friendly" and cfg.showF) or (st == "neutral" and cfg.showN) or (st == "enemy" and cfg.showE)
                if not (hum and root and up) or hum.Health <= 0 or not show then
                    hideDrawings(o)
                    if o.char3 then clear3d(o); restoreChar(o) end
                else
                    local upPos = up.Position
                    local dist = (camPos - upPos).Magnitude
                    if cfg.max > 0 and dist > cfg.max then
                        hideDrawings(o)
                        if o.char3 then show3d(o, false, cfg) end
                    else
                        local c = SC[st]
                        if doRank then ranks[#ranks + 1] = { o, dist } end

                        -- 3D layers: only when something changed, a few players per frame
                        if cfg.hl or cfg.mat or o.char3 then
                            local dn = downedOf(o, ch, now)
                            if dn ~= o.dn then o.dn = dn; o.dirty = true; o.next3 = 0 end   -- knocked out / back up: the body was swapped
                            local sig = SIG[st]
                            if (o.char3 ~= ch or o.sig3 ~= sig or now >= (o.next3 or 0)) and budget > 0 then
                                budget = budget - 1
                                if o.char3 ~= ch then clear3d(o); restoreChar(o) end
                                apply3d(o, ch, c, cfg, now)
                                o.char3, o.sig3, o.next3 = ch, sig, now + 2.5 + math.random()
                            end
                            if o.char3 then
                                local near = near3[o]
                                if near == nil then near = true end
                                show3d(o, near, cfg)
                            end
                        end

                        -- 2D part. Far players are redrawn less often: their drawings stay where they were in between.
                        local stride = dist > 450 and 4 or (dist > 220 and 2 or 1)
                        if stride == 1 or not o.shown or (frameN + o.phase) % stride == 0 then
                            local sp, on = cam:WorldToViewportPoint(upPos + Vector3.new(0, 0.5, 0))
                            if not (on and sp.Z > 0) or not DRAW then
                                hideDrawings(o)
                            else
                                o.shown = true
                                local op = cam:WorldToViewportPoint(upPos - Vector3.new(0, 0.5, 0))
                                local diff = op.Y - sp.Y
                                local ys, xs = diff * 6, diff * 4
                                local size = Vector2.new(xs, ys)
                                local pos = Vector2.new(op.X - xs / 2, op.Y - ys / 2)

                                if cfg.box then
                                    if cfg.boxStyle == "Corner" then
                                        off(o, "box"); off(o, "boxOut")
                                        local cw, ch = xs*0.26, ys*0.22
                                        local BK = Color3.fromRGB(0,0,0)
                                        local function sc(key, ax, ay, bx, by, col)
                                            local w = dr(o, key); if not w then return end
                                            S(w,"From",Vector2.new(ax,ay)); S(w,"To",Vector2.new(bx,by)); S(w,"Color",col); S(w,"Visible",true)
                                        end
                                        local x2,y2 = pos.X+xs, pos.Y+ys
                                        sc("c1",pos.X,pos.Y,pos.X+cw,pos.Y,BK); sc("c2",pos.X,pos.Y,pos.X,pos.Y+ch,BK)
                                        sc("c3",x2,pos.Y,x2-cw,pos.Y,BK);       sc("c4",x2,pos.Y,x2,pos.Y+ch,BK)
                                        sc("c5",pos.X,y2,pos.X+cw,y2,BK);       sc("c6",pos.X,y2,pos.X,y2-ch,BK)
                                        sc("c7",x2,y2,x2-cw,y2,BK);             sc("c8",x2,y2,x2,y2-ch,BK)
                                        sc("c9",pos.X,pos.Y,pos.X+cw,pos.Y,c.Box); sc("c10",pos.X,pos.Y,pos.X,pos.Y+ch,c.Box)
                                        sc("c11",x2,pos.Y,x2-cw,pos.Y,c.Box);      sc("c12",x2,pos.Y,x2,pos.Y+ch,c.Box)
                                        sc("c13",pos.X,y2,pos.X+cw,y2,c.Box);      sc("c14",pos.X,y2,pos.X,y2-ch,c.Box)
                                        sc("c15",x2,y2,x2-cw,y2,c.Box);            sc("c16",x2,y2,x2,y2-ch,c.Box)
                                    else
                                        for i = 1, 16 do off(o, "c"..i) end
                                        local b, bo = dr(o, "box"), dr(o, "boxOut")
                                        if b and bo then
                                            S(b,"Size",size); S(b,"Position",pos); S(b,"Color",c.Box); S(b,"Visible",true)
                                            S(bo,"Size",size); S(bo,"Position",pos); S(bo,"Color",cBoxOut); S(bo,"Visible",true)
                                        end
                                    end
                                else off(o,"box"); off(o,"boxOut"); for i=1,16 do off(o,"c"..i) end end

                                if cfg.img then
                                    local style, opa, ic = cfg.img3, cfg.imgOp, c.Image
                                    if style == "fill" then
                                        local d = dr(o, "img")
                                        if d then S(d, "Position", pos); S(d, "Size", size); S(d, "Color", ic); S(d, "Transparency", opa); S(d, "Visible", true) end
                                        off(o, "glow"); offSlices(o, "ig")
                                    elseif style == "glow" then
                                        local d = dr(o, "glow")
                                        if d then S(d, "Position", pos); S(d, "Size", size); S(d, "Color", ic); S(d, "Transparency", math.clamp(opa + 0.2, 0, 1)); S(d, "Visible", true) end
                                        off(o, "img"); offSlices(o, "ig")
                                    else
                                        off(o, "img"); off(o, "glow")
                                        slices(o, "ig", pos.X, pos.Y, xs, ys, ic, ic, opa)
                                        for k = 1, NS do local s = o.d["ig" .. k]; if s then S(s, "Transparency", opa * (1 - (k - 1) / NS)) end end
                                    end
                                else off(o, "img"); off(o, "glow"); offSlices(o, "ig") end

                                if cfg.name then
                                    local d = dr(o, "name")
                                    if d then
                                        S(d, "Text", cfg.display and p.DisplayName or p.Name); S(d, "Size", 13); S(d, "Font", cfg.mainFont); S(d, "Color", c.Name)
                                        S(d, "Position", pos + Vector2.new(xs / 2, -15)); S(d, "Visible", true)
                                    end
                                else off(o, "name") end

                                if cfg.showDist then
                                    local dw = dr(o, "dist")
                                    if dw then
                                        S(dw, "Text", dist.."m"); S(dw, "Size", 11); S(dw, "Font", cfg.mainFont)
                                        S(dw, "Color", c.Box); S(dw, "Position", pos + Vector2.new(xs/2, ys+3)); S(dw, "Visible", true)
                                    end
                                else off(o, "dist") end

                                local ys2 = ys + 2
                                if cfg.hp then
                                    o.hpv = o.hpv + (math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1) - o.hpv) * math.min(1, lastDt * 14)
                                    local ob = dr(o, "hpOut")
                                    if ob then S(ob, "Position", pos - Vector2.new(6, 1)); S(ob, "Size", Vector2.new(4, ys2)); S(ob, "Color", cHpOut); S(ob, "Visible", true) end
                                    local hs = o.hpv * (ys2 - 2)
                                    local bpx, bpy = pos.X - 5, pos.Y + ys2 - hs - 2
                                    if cfg.hpGrad then
                                        off(o, "hpFill")
                                        slices(o, "hg", bpx, bpy, 2, hs, cHpG, c.Health, 1)
                                    else
                                        offSlices(o, "hg")
                                        local f = dr(o, "hpFill")
                                        if f then S(f, "Position", Vector2.new(bpx, bpy)); S(f, "Size", Vector2.new(2, hs)); S(f, "Color", c.Health); S(f, "Visible", true) end
                                    end
                                else off(o, "hpOut"); off(o, "hpFill"); offSlices(o, "hg") end

                                local armorShown = false
                                if cfg.ar then
                                    local arm, armMax = armorOf(o, ch, now)
                                    arm = arm or 0
                                    if not cfg.hideArm or arm > 0 then
                                        armorShown = true
                                        local sx = 6 + (cfg.hp and 5 or 0)
                                        local ob = dr(o, "arOut")
                                        if ob then S(ob, "Position", pos - Vector2.new(sx, 1)); S(ob, "Size", Vector2.new(4, ys2)); S(ob, "Color", cArOut); S(ob, "Visible", true) end
                                        local asz = math.clamp(arm / math.max(armMax, 1), 0, 1) * (ys2 - 2)
                                        local bpx, bpy = pos.X - sx + 1, pos.Y + ys2 - asz - 2
                                        if cfg.arGrad then
                                            off(o, "arFill")
                                            slices(o, "ag", bpx, bpy, 2, asz, cArG, c.Armor, 1)
                                        else
                                            offSlices(o, "ag")
                                            local f = dr(o, "arFill")
                                            if f then S(f, "Position", Vector2.new(bpx, bpy)); S(f, "Size", Vector2.new(2, asz)); S(f, "Color", c.Armor); S(f, "Visible", true) end
                                        end
                                    end
                                end
                                if not armorShown then off(o, "arOut"); off(o, "arFill"); offSlices(o, "ag") end

                                if cfg.ht and not (cfg.hideFull and hum.Health >= hum.MaxHealth - 0.5) then
                                    local d = dr(o, "hpTxt")
                                    if d then
                                        local hv = math.floor(hum.Health + 0.5)
                                        if o.hpV ~= hv then o.hpV = hv; o.hpS = tostring(hv) end
                                        S(d, "Text", o.hpS); S(d, "Size", 11); S(d, "Font", cfg.smallFont); S(d, "Color", c["Health Text"])
                                        if o.hpW1 ~= hv or o.hpW2 ~= cfg.smallFont then o.hpW1, o.hpW2 = hv, cfg.smallFont; o.hpW = d.d.TextBounds.X end   -- TextBounds is slow: only when the text changed
                                        S(d, "Position", pos - Vector2.new(8 + (armorShown and 5 or 0), 1) - Vector2.new(o.hpW or 0, 0)); S(d, "Visible", true)
                                    end
                                else off(o, "hpTxt") end

                                local tool
                                if cfg.toolT or cfg.toolI then
                                    if now >= (o.toolAt or 0) then o.toolAt = now + 0.3; o.tool = ch:FindFirstChildOfClass("Tool") end
                                    tool = o.tool
                                    if tool and tool.Parent ~= ch then tool = nil end
                                end
                                if cfg.toolT and tool then
                                    local d = dr(o, "tool")
                                    if d then
                                        if o.toolFor ~= tool or o.toolUp ~= cfg.upper then
                                            o.toolFor, o.toolUp = tool, cfg.upper
                                            o.toolS = cfg.upper and tool.Name:upper() or tool.Name:lower()
                                        end
                                        S(d, "Text", o.toolS); S(d, "Size", 11); S(d, "Font", cfg.smallFont); S(d, "Color", c["Tool Text"])
                                        S(d, "Position", pos + Vector2.new(xs / 2, ys2)); S(d, "Visible", true)
                                    end
                                else off(o, "tool") end
                                if cfg.toolI and tool and tool.TextureId ~= "" then
                                    local ic = o.icon
                                    local img, icol = tool.TextureId, c["Tool Icon"]
                                    if o.iconImg ~= img then o.iconImg = img; ic.Image = img end
                                    if o.iconCol ~= icol then o.iconCol = icol; ic.ImageColor3 = icol end
                                    ic.Position = UDim2.fromOffset(pos.X + (xs - 24) / 2, pos.Y + ys2 + ((cfg.toolT and 11) or 0))
                                    if not o.iconVis then o.iconVis = true; ic.Visible = true end
                                elseif o.iconVis then o.iconVis = false; o.icon.Visible = false end

                                -- Tracer
                                if cfg.tracer then
                                    local vp = workspace.CurrentCamera.ViewportSize
                                    local org = cfg.tracerOrigin
                                    local ty = org == "Top" and 0 or (org == "Center" and vp.Y/2 or vp.Y)
                                    local from = Vector2.new(vp.X/2, ty)
                                    local to   = Vector2.new(pos.X + xs/2, pos.Y + ys)
                                    local to2  = Vector2.new(pos.X + xs/2, pos.Y)
                                    local tgt  = (org == "Top") and to2 or to
                                    local tr = dr(o,"tracer"); local tro = dr(o,"tracerOut")
                                    if tr then S(tr,"From",from); S(tr,"To",tgt); S(tr,"Color",c["Tracer"]); S(tr,"Thickness",1); S(tr,"Visible",true) end
                                    if tro then S(tro,"From",from); S(tro,"To",tgt); S(tro,"Color",Color3.fromRGB(0,0,0)); S(tro,"Thickness",3); S(tro,"Visible",true) end
                                else off(o,"tracer"); off(o,"tracerOut") end

                                -- Head dot
                                if cfg.headDot then
                                    local hp = ch:FindFirstChild("Head") or up
                                    if hp then
                                        local hsp, hon = cam:WorldToViewportPoint(hp.Position)
                                        if hon and hsp.Z > 0 then
                                            local hdv = Vector2.new(hsp.X, hsp.Y)
                                            local hd = dr(o,"headDot"); local hdo = dr(o,"headDotOut")
                                            if hd  then S(hd, "Position",hdv); S(hd, "Color",c["Head Dot"]); S(hd, "Radius",4); S(hd, "Visible",true) end
                                            if hdo then S(hdo,"Position",hdv); S(hdo,"Color",Color3.fromRGB(0,0,0)); S(hdo,"Radius",6); S(hdo,"Visible",true) end
                                        else off(o,"headDot"); off(o,"headDotOut") end
                                    end
                                else off(o,"headDot"); off(o,"headDotOut") end

                                -- Skeleton
                                if cfg.skeleton then
                                    local function skelPt(partName)
                                        local pt = ch:FindFirstChild(partName)
                                        if pt then local sv,son=cam:WorldToViewportPoint(pt.Position); if son and sv.Z>0 then return Vector2.new(sv.X,sv.Y) end end
                                    end
                                    local head=skelPt("Head"); local neck=skelPt("UpperTorso") or skelPt("Torso")
                                    local chest=skelPt("UpperTorso") or skelPt("Torso"); local hips=skelPt("LowerTorso") or skelPt("Torso")
                                    local rSh=skelPt("RightUpperArm") or skelPt("Right Arm"); local lSh=skelPt("LeftUpperArm") or skelPt("Left Arm")
                                    local rEl=skelPt("RightLowerArm"); local lEl=skelPt("LeftLowerArm")
                                    local rHnd=skelPt("RightHand"); local lHnd=skelPt("LeftHand")
                                    local rKn=skelPt("RightUpperLeg") or skelPt("Right Leg"); local lKn=skelPt("LeftUpperLeg") or skelPt("Left Leg")
                                    local rFt=skelPt("RightFoot") or skelPt("Right Leg"); local lFt=skelPt("LeftFoot") or skelPt("Left Leg")
                                    local BK=Color3.fromRGB(0,0,0)
                                    local function skelLine(key, a, b)
                                        if not a or not b then off(o,key); if cfg.skelOut then off(o,key.."o") end; return end
                                        local w=dr(o,key); if w then S(w,"From",a); S(w,"To",b); S(w,"Color",c.Skeleton); S(w,"Visible",true) end
                                        if cfg.skelOut then local wo=dr(o,key.."o"); if wo then S(wo,"From",a); S(wo,"To",b); S(wo,"Color",BK); S(wo,"Visible",true) end end
                                    end
                                    skelLine("sk1",head,neck); skelLine("sk2",neck,chest); skelLine("sk3",chest,hips)
                                    skelLine("sk4",chest,rSh); skelLine("sk5",rSh,rEl); skelLine("sk6",rEl,rHnd)
                                    skelLine("sk7",chest,lSh); skelLine("sk8",lSh,lEl); skelLine("sk9",lEl,lHnd)
                                else
                                    for i=1,9 do off(o,"sk"..i); off(o,"sk"..i.."o") end
                                end
                            end
                        end
                    end
                end
            end

            if doRank then   -- the nearest N get the 3D layers
                table.sort(ranks, function(a, b) return a[2] < b[2] end)
                for k = 1, #ranks do near3[ranks[k][1]] = (k <= cfg.n3) end
            end
        end
        pcall(function() RunService:BindToRenderStep("ExoraEspPlayers", Enum.RenderPriority.Camera.Value + 2, function(dt)
            lastDt = dt
            local ok, e = pcall(frame, dt); if not ok then warn("EXORA ESP: " .. tostring(e)) end
        end) end)
        ENV.EXORA._espobjs = objs   -- test hook (read-only peek at the drawings)
        track({ Disconnect = function()
            pcall(function() RunService:UnbindFromRenderStep("ExoraEspPlayers") end)
            for part in pairs(origMat) do restoreMaterial(part) end
            for p in pairs(objs) do drop(p) end
            pcall(gui.Destroy, gui); pcall(folder.Destroy, folder)
        end })
    end

    -- ---------- Visuals / Effects: bullet tracers + impacts, hit markers, damage numbers, hit skeleton / particles / overlay / chams / sound ----------
    -- A "shot" is a left click with a tool in hand: the tracer goes from the tool to where the cursor ray lands. It counts as a "hit" when the
    -- player on that ray really loses health a moment later (so nothing fires for misses or for walls in the way).
    do
        local FX = "Visuals/Effects/"
        local function v(k) return Values[FX .. k] end
        local function col(k) return colorFrom(v(k), COLORS.White) end
        local function secs(k, d) return (v(k) or d) / 1000 end
        local TS = game:GetService("TweenService")
        local SoundService = game:GetService("SoundService")
        local GuiSvc = game:GetService("GuiService")
        local terrain = workspace.Terrain
        local folder = Instance.new("Folder"); folder.Name = "ExoraFx"; folder.Parent = workspace
        local overlay = Instance.new("ScreenGui")
        overlay.Name = "ExoraFx"; overlay.IgnoreGuiInset = true; overlay.ResetOnSpawn = false; overlay.DisplayOrder = 40
        overlay.Parent = (gethui and gethui()) or lp:WaitForChild("PlayerGui")

        local function tw_(inst, props, t, style)
            pcall(function() TS:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play() end)
        end
        local function kill(i) pcall(function() i:Destroy() end) end
        local function dead(inst, t) task.delay(t, kill, inst) end
        local function hold(pos, size)   -- invisible anchored part that effects hang on
            local p = Instance.new("Part")
            p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
            p.Size = size or Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(pos); p.Parent = folder
            return p
        end
        local function cursor()
            if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then return cam.ViewportSize / 2 end
            return UIS:GetMouseLocation() - GuiSvc:GetGuiInset()
        end

        -- 2D things drawn every frame (Drawing lines): 2D hit marker + "line" tracers
        local drawn = {}
        local function newLine()
            if not Drawing then return nil end
            local ok, l = pcall(Drawing.new, "Line")
            if ok and l then return l end
        end

        -- true once the game itself spawned a "BULLET_RAYS" object: from then on the tracer / impact come from that (and replace it),
        -- the click-based fallback below is only for games without such objects
        local seenBR = false

        -- ---------- tracers ----------
        local BEAMS = {
            laser = { tex = "rbxassetid://12781800668", w = 0.25, speed = 1.5, len = 2, em = 3, br = 2.5 },
            light = { tex = "http://www.roblox.com/asset/?id=2382169232", w = 0.25, speed = 2, len = 15, em = 3, br = 1 },
            flow  = { tex = "rbxassetid://12788927812", w = 0.2, speed = 2.5, len = 2, em = 3, br = 5 },
        }
        local function tracer(from, to)
            local life = secs("Tracer Time", 800)
            local style = v("Tracer Style") or "laser"
            if style == "line" then
                local l, o = newLine(), newLine()
                if l and o then drawn[#drawn + 1] = { kind = "tracer", a = from, b = to, line = l, outline = o, t0 = os.clock(), life = life, color = col("Tracer Color") } end
                return
            end
            local cfg = BEAMS[style] or BEAMS.laser
            local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
            a0.WorldPosition, a1.WorldPosition = from, to
            a0.Parent, a1.Parent = terrain, terrain
            local b = Instance.new("Beam")
            b.Attachment0, b.Attachment1, b.FaceCamera = a0, a1, true
            b.Texture, b.TextureSpeed, b.TextureLength = cfg.tex, cfg.speed, cfg.len
            b.Width0, b.Width1, b.LightEmission, b.Brightness = cfg.w, cfg.w, cfg.em, cfg.br
            b.Color = ColorSequence.new(col("Tracer Color"), col("Tracer End Color"))
            b.Parent = folder
            task.delay(life, function()
                tw_(b, { Width0 = 0, Width1 = 0 }, 0.2)
                task.delay(0.25, function() kill(b); kill(a0); kill(a1) end)
            end)
        end

        local function impact(pos)
            local life = secs("Impact Time", 800)
            local p = Instance.new("Part")
            p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
            p.Material, p.Color, p.Transparency = Enum.Material.Neon, col("Impact Color"), 0.15
            p.Shape = (v("Impact Style") == "cube") and Enum.PartType.Block or Enum.PartType.Ball
            p.Size = Vector3.new(0.4, 0.4, 0.4); p.CFrame = CFrame.new(pos); p.Parent = folder
            local anim = v("Impact Animation") or "pop"
            if anim == "pop" then tw_(p, { Size = Vector3.new(2, 2, 2), Transparency = 1 }, life)
            elseif anim == "fade" then tw_(p, { Transparency = 1 }, life) end
            dead(p, life + 0.1)
        end

        -- ---------- replacing the game's own bullet effects ----------
        -- Boom Hood spawns workspace.Ignored.BULLET_RAYS per bullet: a Beam (tracer), a PointLight and ParticleEmitters (impact sparks);
        -- the attribute OwnerCharacter says whose bullet it is. Yours get their beam / light / sparks removed and ours drawn instead.
        local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
        local ignored = workspace:FindFirstChild("Ignored")
        if ignored then
            track(ignored.ChildAdded:Connect(function(o)
                if o.Name ~= "BULLET_RAYS" then return end
                seenBR = true
                task.wait()   -- the beam and attachments are parented right after the part
                if not o.Parent or o:GetAttribute("OwnerCharacter") ~= lp.Name then return end
                local tr, im = v("Bullet Tracers"), v("Bullet Impacts")
                if not (tr or im) then return end
                local beam = o:FindFirstChildOfClass("Beam")
                local a0, a1 = beam and beam.Attachment0, beam and beam.Attachment1
                if not (a0 and a1) then return end
                local from, to = a0.WorldPosition, a1.WorldPosition
                for _, d in ipairs(o:GetDescendants()) do
                    if tr and (d:IsA("Beam") or d:IsA("PointLight") or d:IsA("Trail")) then kill(d) end
                    if im and d:IsA("ParticleEmitter") then kill(d) end
                end
                if tr then tracer(from, to) end
                if im then
                    -- only where the bullet really ended on something (not at its maximum range in the air)
                    local ch = lp.Character
                    rp.FilterDescendantsInstances = ch and { ch, folder } or { folder }
                    local dir = to - from
                    local res = dir.Magnitude > 0.1 and workspace:Raycast(from, dir.Unit * (dir.Magnitude + 1.5), rp)
                    if res then impact(res.Position) end
                end
            end))
        end

        -- ---------- hit effects ----------
        local PARTICLES = { sparks = "rbxasset://textures/particles/sparkles_main.dds", bubble = "rbxasset://textures/particles/smoke_main.dds",
            orbs = "rbxasset://textures/particles/sparkles_main.dds", air = "rbxasset://textures/particles/smoke_main.dds" }
        local SOUNDS = { ping = "rbxasset://sounds/electronicpingshort.wav", click = "rbxasset://sounds/clickfast.wav",
            bass = "rbxasset://sounds/bass.mp3", button = "rbxasset://sounds/button.wav" }

        local function onHit(plr, hum, pos, dmg, lethal)
            local c = lethal and col("Kill Color") or col("Hit Color")
            local t = secs("Hit Effect Time", 800)
            if v("Hit Notifications") and F.toast then
                F.toast(nil, ("Hit %s  -%d%s"):format(plr.DisplayName, math.floor(dmg + 0.5), lethal and "  (kill)" or ""))
            end
            if v("Hit Marker 2D") then
                local ls = {}
                for i = 1, 4 do ls[i] = newLine() end
                if ls[4] then drawn[#drawn + 1] = { kind = "marker", lines = ls, t0 = os.clock(), life = t, color = c } end
            end
            if v("Hit Marker 3D") then
                local p = hold(pos)
                local bb = Instance.new("BillboardGui")
                bb.Size, bb.AlwaysOnTop, bb.Adornee, bb.Parent = UDim2.fromOffset(26, 26), true, p, p
                for _, rot in ipairs({ 45, -45 }) do
                    local f = Instance.new("Frame")
                    f.AnchorPoint, f.Position, f.Size, f.Rotation = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(3, 24), rot
                    f.BackgroundColor3, f.BorderSizePixel, f.Parent = c, 0, bb
                    tw_(f, { BackgroundTransparency = 1 }, t)
                end
                dead(p, t + 0.1)
            end
            if v("Damage Numbers") then
                local p = hold(pos + Vector3.new(0, 1.5, 0))
                local bb = Instance.new("BillboardGui")
                bb.Size, bb.AlwaysOnTop, bb.Adornee, bb.StudsOffset, bb.Parent = UDim2.fromOffset(90, 30), true, p, Vector3.new(0, 0, 0), p
                local l = Instance.new("TextLabel")
                l.BackgroundTransparency, l.Size, l.Text, l.TextColor3 = 1, UDim2.fromScale(1, 1), "-" .. math.floor(dmg + 0.5), c
                l.TextStrokeTransparency, l.Font, l.TextScaled, l.Parent = 0, Enum.Font.GothamBold, true, bb
                tw_(bb, { StudsOffset = Vector3.new(0, 2.5, 0) }, t + 0.2)
                tw_(l, { TextTransparency = 1, TextStrokeTransparency = 1 }, t + 0.2)
                dead(p, t + 0.3)
            end
            local ch = hum.Parent
            if v("Hit Skeleton") and ch then
                for _, m in ipairs(ch:GetDescendants()) do
                    if m:IsA("Motor6D") and m.Part0 and m.Part1 then
                        local a, b = m.Part0.Position, m.Part1.Position
                        local d = (b - a).Magnitude
                        if d > 0.05 then
                            local bone = Instance.new("Part")
                            bone.Anchored, bone.CanCollide, bone.CanQuery, bone.CanTouch = true, false, false, false
                            bone.Material, bone.Color, bone.Transparency = Enum.Material.Neon, c, 0.2
                            bone.Size = Vector3.new(0.12, 0.12, d); bone.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -d / 2); bone.Parent = folder
                            tw_(bone, { Transparency = 1 }, t)
                            dead(bone, t + 0.1)
                        end
                    end
                end
            end
            if v("Hit Particles") then
                local p = hold(pos)
                local pe = Instance.new("ParticleEmitter")
                pe.Texture = PARTICLES[v("Particle Type") or "sparks"] or PARTICLES.sparks
                pe.Color, pe.LightEmission, pe.Rate = ColorSequence.new(c), 1, 0
                pe.Lifetime, pe.Speed, pe.SpreadAngle = NumberRange.new(0.3, 0.6), NumberRange.new(8, 16), Vector2.new(180, 180)
                pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
                pe.Parent = p
                pe:Emit(20)
                dead(p, 1.2)
            end
            if v("Hit Overlay") then
                local f = Instance.new("Frame")
                f.Size, f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.Parent = UDim2.fromScale(1, 1), c, 0.75, 0, overlay
                tw_(f, { BackgroundTransparency = 1 }, t)
                dead(f, t + 0.1)
            end
            if v("Hit Chams") and ch then
                local h = Instance.new("Highlight")
                h.Adornee, h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = ch, c, c, 0.5, 0
                h.DepthMode, h.Parent = Enum.HighlightDepthMode.AlwaysOnTop, folder
                tw_(h, { FillTransparency = 1, OutlineTransparency = 1 }, t)
                dead(h, t + 0.1)
            end
            if v("Hit Sound") then
                local s = Instance.new("Sound")
                s.SoundId, s.Volume, s.Parent = SOUNDS[v("Hit Sound Type") or "ping"] or SOUNDS.ping, (v("Hit Volume") or 100) / 100, SoundService
                s:Play()
                dead(s, 3)
            end
        end

        -- ---------- shot detection ----------
        local lastShot = 0
        local function onShot(tool)
            local ch = lp.Character
            if not ch then return end
            local anyOn = v("Bullet Tracers") or v("Bullet Impacts") or v("Hit Marker 2D") or v("Hit Marker 3D") or v("Damage Numbers") or v("Hit Skeleton")
                or v("Hit Particles") or v("Hit Overlay") or v("Hit Chams") or v("Hit Sound") or v("Hit Notifications")
            if not anyOn then return end
            local handle = tool:FindFirstChild("Handle") or ch:FindFirstChild("HumanoidRootPart")
            if not handle then return end
            local cp = cursor()
            local ray = cam:ViewportPointToRay(cp.X, cp.Y)
            rp.FilterDescendantsInstances = { ch, folder }
            local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, rp)
            local endPos = res and res.Position or (ray.Origin + ray.Direction * 300)
            -- in games that spawn their own bullet objects (seenBR) the tracer / impact come from those and replace them
            if v("Bullet Tracers") and not seenBR then tracer(handle.Position, endPos) end
            if res and v("Bullet Impacts") and not seenBR then impact(res.Position) end
            -- who was on the line? (walk up to a character that belongs to another player)
            local m = res and res.Instance:FindFirstAncestorWhichIsA("Model")
            local plr
            while m and not plr do plr = Players:GetPlayerFromCharacter(m); if not plr then m = m:FindFirstAncestorWhichIsA("Model") end end
            local hum = plr and plr ~= lp and m:FindFirstChildOfClass("Humanoid")
            if hum then
                local h0, pos = hum.Health, res.Position
                task.delay(0.35, function()
                    local dmg = h0 - hum.Health
                    if dmg > 0.5 then onHit(plr, hum, pos, dmg, hum.Health <= 0) end
                end)
            end
        end
        track(UIS.InputBegan:Connect(function(i, gpe)
            if gpe or i.UserInputType ~= Enum.UserInputType.MouseButton1 or UIS:GetFocusedTextBox() then return end
            local ch = lp.Character
            local tool = ch and ch:FindFirstChildOfClass("Tool")
            if not tool then return end
            local now = os.clock()
            if now - lastShot < 0.04 then return end
            lastShot = now
            local ok, e = pcall(onShot, tool); if not ok then warn("EXORA effects: " .. tostring(e)) end
        end))

        -- per-frame drawing: 2D marker + line tracers
        track(RunService.RenderStepped:Connect(function()
            local now = os.clock()
            for i = #drawn, 1, -1 do
                local d = drawn[i]
                local age = (now - d.t0) / d.life
                if age >= 1 then
                    if d.lines then for _, l in ipairs(d.lines) do pcall(l.Remove, l) end end
                    if d.line then pcall(d.line.Remove, d.line); pcall(d.outline.Remove, d.outline) end
                    table.remove(drawn, i)
                elseif d.kind == "marker" then
                    local p = UIS:GetMouseLocation()
                    local dirs = { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) }
                    for k, l in ipairs(d.lines) do
                        l.From, l.To = p + dirs[k] * 4, p + dirs[k] * 11
                        l.Color, l.Thickness, l.Transparency, l.Visible = d.color, 2, 1 - age, true
                    end
                else   -- line tracer: outline under, colour on top
                    local a, aon = cam:WorldToViewportPoint(d.a)
                    local b, bon = cam:WorldToViewportPoint(d.b)
                    local show = aon and bon and a.Z > 0 and b.Z > 0
                    d.line.Visible, d.outline.Visible = show, show
                    if show then
                        local from, to = Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y)
                        d.outline.From, d.outline.To, d.outline.Color, d.outline.Thickness, d.outline.Transparency = from, to, COLORS.Black, 3, 1 - age
                        d.line.From, d.line.To, d.line.Color, d.line.Thickness, d.line.Transparency = from, to, d.color, 1, 1 - age
                    end
                end
            end
        end))

        track({ Disconnect = function()
            kill(folder); kill(overlay)
            for _, d in ipairs(drawn) do
                if d.lines then for _, l in ipairs(d.lines) do pcall(l.Remove, l) end end
                if d.line then pcall(d.line.Remove, d.line); pcall(d.outline.Remove, d.outline) end
            end
            drawn = {}
        end })
        ENV.EXORA._shotfx = { tracer = tracer, impact = impact, hit = onHit }   -- test hook (play the effects without shooting)
    end

    -- ---------- Visuals / World (weather, background noise, motion blur, rendering) + Visuals / Local (your own character) ----------
    do
        local WK, LK = "Visuals/World/", "Visuals/Local/"
        local function w(k) return Values[WK .. k] end
        local function l(k) return Values[LK .. k] end
        local SoundService = game:GetService("SoundService")
        local StarterGui = game:GetService("StarterGui")
        local function kill(i) pcall(function() i:Destroy() end) end

        -- ----- weather: an emitter box that follows the camera (same particle settings as the reference) -----
        local NS, NSK = NumberSequence.new, NumberSequenceKeypoint.new
        local WEATHER = {
            rain = { Speed = NumberRange.new(60, 60), LockedToPart = true, Rate = 600, Texture = "rbxassetid://1822883048", EmissionDirection = Enum.NormalId.Bottom,
                Transparency = NS({ NSK(0, 1), NSK(0.25, 0.784), NSK(0.75, 0.784), NSK(1, 1) }), Lifetime = NumberRange.new(0.8, 0.8),
                LightEmission = 0.05, LightInfluence = 0.9, Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, Size = NS({ NSK(0, 10), NSK(1, 10) }) },
            snow = { Transparency = NS({ NSK(0, 0.737), NSK(0.973, 0.768), NSK(1, 1) }), Texture = "http://www.roblox.com/asset/?id=99851851",
                SpreadAngle = Vector2.new(50, 50), Speed = NumberRange.new(30, 30), LightEmission = 0.5, Rate = 1000, EmissionDirection = Enum.NormalId.Bottom,
                Size = NS({ NSK(0, 0.33), NSK(0.551, 0.4), NSK(1, 0.33) }) },
            ["light rain"] = { LockedToPart = true, Rate = 500, Squash = NS({ NSK(0, 3), NSK(1, 3) }), LightInfluence = 0.3,
                Transparency = NS({ NSK(0, 0), NSK(0.435, 0), NSK(1, 0) }), Texture = "rbxasset://textures/particles/sparkles_main.dds",
                Speed = NumberRange.new(30, 50), Lifetime = NumberRange.new(9, 9), LightEmission = 0.5, Brightness = 2, EmissionDirection = Enum.NormalId.Bottom,
                Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, Size = NS({ NSK(0, 0.2), NSK(1, 0.2) }) },
        }
        local wPart, wEm, wSig
        -- ----- background noise (Roblox sounds from the reference) -----
        local NOISE = { ["windy winter"] = "rbxassetid://6046340391", ["light rain"] = "rbxassetid://18862087062", thunderstorm = "rbxassetid://4305545740",
            night = "rbxassetid://179507208", day = "rbxassetid://6189453706" }
        local sound
        -- ----- motion blur -----
        local blur, lastLook = nil, nil
        local rendering = true

        local acc = 0
        local function slow()
            -- weather
            if w("Weather") then
                local sig = tostring(w("Weather Type")) .. tostring(w("Weather Color")) .. tostring(w("Weather Rate"))
                if not (wPart and wPart.Parent) or sig ~= wSig then
                    if wPart then kill(wPart) end
                    wSig = sig
                    wPart = Instance.new("Part")
                    wPart.Size, wPart.CanCollide, wPart.Massless, wPart.CastShadow, wPart.Transparency, wPart.Anchored = Vector3.new(40, 40, 85), false, true, false, 1, true
                    wPart.CanQuery, wPart.CanTouch, wPart.Name = false, false, "ExoraWeather"
                    wPart.Parent = workspace
                    wEm = Instance.new("ParticleEmitter")
                    for k, x in pairs(WEATHER[w("Weather Type") or "rain"] or WEATHER.rain) do pcall(function() wEm[k] = x end) end
                    wEm.Rate = math.max(1, (WEATHER[w("Weather Type") or "rain"] or WEATHER.rain).Rate * (w("Weather Rate") or 100) / 100)
                    wEm.Color = ColorSequence.new(colorFrom(w("Weather Color"), COLORS.White))
                    wEm.Parent = wPart
                end
            elseif wPart then kill(wPart); wPart, wEm, wSig = nil, nil, nil end
            -- background noise
            if w("Background Noise") then
                if not (sound and sound.Parent) then
                    sound = Instance.new("Sound"); sound.Looped, sound.Name = true, "ExoraNoise"; sound.Parent = SoundService
                end
                local id = NOISE[w("Noise Sound") or "night"]
                if sound.SoundId ~= id then sound.SoundId = id; sound:Play() end
                sound.Volume = (w("Noise Volume") or 25) / 65
                if not sound.IsPlaying then sound:Play() end
            elseif sound then kill(sound); sound = nil end
            -- rendering / chat
            local want = not w("Disable Rendering")
            if want ~= rendering then rendering = want; pcall(function() RunService:Set3dRenderingEnabled(want) end) end
            if w("Force Chat Visible") then pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true) end) end
        end

        -- ----- your own character -----
        local origMat = {}
        local function restore(part)
            local m = origMat[part]; if not m then return end
            origMat[part] = nil
            pcall(function() part.Material, part.Color, part.Transparency = m[1], m[2], m[3] end)
        end
        local function look(part, mat, col)
            if not origMat[part] then origMat[part] = { part.Material, part.Color, part.Transparency } end
            part.Material, part.Color = mat, col
        end
        local function realPart(d)   -- skips the game's invisible helper parts
            if not d:IsA("BasePart") or d.Name == "HumanoidRootPart" or d.Name == "Hitbox" then return false end
            local t = origMat[d] and origMat[d][3] or d.Transparency
            return t < 0.95 and not d:FindFirstAncestor("RagdollCollision")
        end
        local hl, aura, gripBase = nil, nil, {}
        local ARMS = { LeftUpperArm = 1, LeftLowerArm = 1, LeftHand = 1, RightUpperArm = 1, RightLowerArm = 1, RightHand = 1, ["Left Arm"] = 1, ["Right Arm"] = 1 }
        local nameOrig = {}
        local heavyAt = 0   -- the part scans (material, name tags) run 2-3 times a second instead of every frame
        local function perFrame()
            cam = workspace.CurrentCamera
            local nowc = os.clock()
            local doHeavy = nowc - heavyAt > 0.4
            if doHeavy then heavyAt = nowc end
            local ch = lp.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            local root = ch and ch:FindFirstChild("HumanoidRootPart")
            if ch and hum and root then
                -- arms stay visible in first person
                if l("Show Arms In First Person") then
                    local head = ch:FindFirstChild("Head")
                    if head and (cam.CFrame.Position - head.Position).Magnitude < 1.5 then
                        for _, d in ipairs(ch:GetChildren()) do if ARMS[d.Name] and d:IsA("BasePart") then d.LocalTransparencyModifier = 0 end end
                    end
                end
                -- highlight on yourself
                if l("Character Highlight") then
                    if not (hl and hl.Parent) then hl = Instance.new("Highlight"); hl.Parent = workspace end
                    hl.Adornee, hl.Enabled = ch, true
                    hl.FillColor, hl.FillTransparency = colorFrom(l("Local Highlight Color"), COLORS.Black), 0.9
                    hl.OutlineColor, hl.OutlineTransparency = colorFrom(l("Local Outline Color"), COLORS.White), 0.2
                elseif hl then kill(hl); hl = nil end
                -- material on yourself / on the held tool
                local tool = ch:FindFirstChildOfClass("Tool")
                if doHeavy and l("Character Material") then
                    local mat = (l("Local Material Type") == "forcefield") and Enum.Material.ForceField or Enum.Material.Neon
                    for _, d in ipairs(ch:GetDescendants()) do
                        if realPart(d) and not (tool and d:IsDescendantOf(tool)) then look(d, mat, colorFrom(l("Local Material Color"), COLORS.Lavender)) end
                    end
                end
                if doHeavy and l("Material Tools") and tool then
                    local mat = (l("Tools Material Type") == "forcefield") and Enum.Material.ForceField or Enum.Material.Neon
                    for _, d in ipairs(tool:GetDescendants()) do if realPart(d) then look(d, mat, colorFrom(l("Tools Material Color"), COLORS.Lavender)) end end
                end
                if doHeavy and (not l("Character Material") or not l("Material Tools")) then
                    for part, _ in pairs(origMat) do
                        local inTool = tool and part:IsDescendantOf(tool)
                        if (inTool and not l("Material Tools")) or (not inTool and not l("Character Material")) or not part.Parent then restore(part) end
                    end
                end
                -- the held tool floats / bobs
                if tool and l("Animated Tools") and tool.RequiresHandle ~= false then
                    if not gripBase[tool] then gripBase[tool] = tool.GripPos end
                    local t = os.clock()
                    local hz, vz = (l("Tool Horizontal Speed") or 30) / 10, (l("Tool Vertical Speed") or 30) / 10
                    tool.GripPos = gripBase[tool] + Vector3.new(math.sin(t * hz) * (l("Tool Horizontal") or 20) / 100, math.sin(t * vz) * (l("Tool Vertical") or 20) / 100, 0)
                else
                    for tl, base in pairs(gripBase) do pcall(function() tl.GripPos = base end); gripBase[tl] = nil end
                end
                -- particle aura
                if l("Particle Aura") then
                    if not (aura and aura.Parent) then aura = Instance.new("ParticleEmitter"); aura.Parent = root end
                    local ty = l("Aura Type") or "sparkles"
                    aura.Texture = (ty == "smoke") and "rbxasset://textures/particles/smoke_main.dds" or "rbxasset://textures/particles/sparkles_main.dds"
                    aura.Color, aura.LightEmission, aura.Rate = ColorSequence.new(colorFrom(l("Aura Color"), COLORS.Lavender)), 1, (ty == "orbs") and 12 or 25
                    aura.Lifetime, aura.Speed, aura.SpreadAngle = NumberRange.new(0.8, 1.4), NumberRange.new(1, 3), Vector2.new(180, 180)
                    aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, (ty == "orbs") and 0.8 or 0.4), NumberSequenceKeypoint.new(1, 0) })
                elseif aura then kill(aura); aura = nil end
            end
            -- other players' name tags
            for _, p in ipairs(doHeavy and Players:GetPlayers() or {}) do
                local h = p ~= lp and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                if h then
                    if l("Hide Player Nametags") then
                        if nameOrig[h] == nil then nameOrig[h] = h.DisplayDistanceType end
                        h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                    elseif nameOrig[h] ~= nil then h.DisplayDistanceType = nameOrig[h]; nameOrig[h] = nil end
                end
            end
            -- motion blur: blur grows with how fast the camera turns
            if w("Motion Blur") then
                if not (blur and blur.Parent) then blur = Instance.new("BlurEffect"); blur.Size = 0; blur.Name = "ExoraMotionBlur"; blur.Parent = Lighting end
                local lv = cam.CFrame.LookVector
                local turn = lastLook and math.deg(math.acos(math.clamp(lv:Dot(lastLook), -1, 1))) or 0
                lastLook = lv
                blur.Size = math.clamp(blur.Size + (math.min(turn * (w("Blur Amount") or 40) / 25, 28) - blur.Size) * 0.25, 0, 28)
            elseif blur then kill(blur); blur, lastLook = nil, nil end
        end
        track(RunService.RenderStepped:Connect(function(dt)
            acc = acc + dt
            if acc >= 0.25 then acc = 0; local ok, e = pcall(slow); if not ok then warn("EXORA world: " .. tostring(e)) end end
            local ok, e = pcall(perFrame); if not ok then warn("EXORA local: " .. tostring(e)) end
        end))
        -- weather follows the camera every frame
        track(RunService.Heartbeat:Connect(function()
            if wPart and wPart.Parent then wPart.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 20, 0)) end
        end))
        track({ Disconnect = function()
            if wPart then kill(wPart) end
            if sound then kill(sound) end
            if blur then kill(blur) end
            if hl then kill(hl) end
            if aura then kill(aura) end
            for part in pairs(origMat) do restore(part) end
            for tl, base in pairs(gripBase) do pcall(function() tl.GripPos = base end) end
            for h, d in pairs(nameOrig) do pcall(function() h.DisplayDistanceType = d end) end
            if not rendering then pcall(function() RunService:Set3dRenderingEnabled(true) end) end
        end })
    end

    -- ---------- automation: auto collect / auto interact / auto rejoin / server hop ----------
    -- Auto Collect / Auto Interact. Boom Hood is full of shop buttons (Ignored.Shop, Karta, ShopStand: Robux purchases),
    -- so nothing that looks like a store is ever touched; Auto Collect only takes dropped cash (Ignored.Drop).
    local BH = F.BH
    local STORE = { "shop", "karta", "purchase", "buy", "robux", "donate", "gamepass", "store", "r$" }
    local function isStore(inst)
        local n = inst:GetFullName():lower()
        for _, w in ipairs(STORE) do if n:find(w, 1, true) then return true end end
        if inst:IsA("ProximityPrompt") then
            local t = (inst.ActionText .. " " .. inst.ObjectText):lower()
            for _, w in ipairs(STORE) do if t:find(w, 1, true) then return true end end
        end
        return false
    end
    local collectList, interactList, listAt = {}, {}, -1e9
    local cool = setmetatable({}, { __mode = "k" })
    local autoAcc = 0
    local function posOf(o)
        local par = o.Parent
        if not par then return nil end
        if par:IsA("BasePart") then return par.Position end
        if par:IsA("Model") then return par:GetPivot().Position end
        local a = par:FindFirstAncestorWhichIsA("BasePart") or par:FindFirstAncestorWhichIsA("Model")
        if a then return a:IsA("BasePart") and a.Position or a:GetPivot().Position end
        return nil
    end
    track(RunService.Heartbeat:Connect(function(dt)
        autoAcc = autoAcc + dt
        if autoAcc < 0.35 then return end
        autoAcc = 0
        local wantC, wantI = Values[A .. "Auto Collect"], Values[A .. "Auto Interact"]
        if not (wantC or wantI) then return end
        local ch, hum, root = char()
        if not root or (BH and F.downed(ch)) then return end
        local now = os.clock()
        if now - listAt > 3 then
            listAt = now; collectList, interactList = {}, {}
            if BH then
                local drop = workspace:FindFirstChild("Ignored") and workspace.Ignored:FindFirstChild("Drop")
                if drop then
                    for _, d in ipairs(drop:GetDescendants()) do
                        if d:IsA("ClickDetector") or d:IsA("ProximityPrompt") then collectList[#collectList + 1] = d end
                    end
                end
            else
                for _, d in ipairs(workspace:GetDescendants()) do
                    if d:IsA("TouchTransmitter") and d.Parent and d.Parent:IsA("BasePart") and not isStore(d.Parent) then collectList[#collectList + 1] = d.Parent end
                end
            end
            for _, d in ipairs(workspace:GetDescendants()) do
                if (d:IsA("ProximityPrompt") or (not BH and d:IsA("ClickDetector"))) and not isStore(d) then interactList[#interactList + 1] = d end
            end
        end
        local range = Values[A .. "Interact Range"] or 12
        if wantC then
            local n = 0
            for _, o in ipairs(collectList) do
                if o.Parent and (cool[o] or 0) < now then
                    local pos = o:IsA("BasePart") and o.Position or posOf(o)
                    if pos and (pos - root.Position).Magnitude <= range then
                        cool[o] = now + 1.2; n = n + 1
                        if o:IsA("ClickDetector") then if fireclickdetector then pcall(fireclickdetector, o) end
                        elseif o:IsA("ProximityPrompt") then if fireproximityprompt then pcall(fireproximityprompt, o) end
                        elseif firetouchinterest then pcall(function() firetouchinterest(root, o, 0); firetouchinterest(root, o, 1) end) end
                        if n >= 6 then break end
                    end
                end
            end
        end
        if wantI then
            local n = 0
            for _, o in ipairs(interactList) do
                if o.Parent and (cool[o] or 0) < now then
                    local pos = posOf(o)
                    if pos and (pos - root.Position).Magnitude <= range then
                        cool[o] = now + 1; n = n + 1
                        if o:IsA("ProximityPrompt") then if fireproximityprompt then pcall(fireproximityprompt, o) end
                        elseif fireclickdetector then pcall(fireclickdetector, o) end
                        if n >= 4 then break end
                    end
                end
            end
        end
    end))

    -- the menu shadows `task` with an animation-scaled wrapper, so real timers use Heartbeat
    local function after(sec, fn)
        local t0, c = os.clock(), nil
        c = RunService.Heartbeat:Connect(function() if os.clock() - t0 >= sec then c:Disconnect(); fn() end end)
    end
    local function rejoin() pcall(function() TeleportService:Teleport(game.PlaceId, lp) end) end
    track(GuiService.ErrorMessageChanged:Connect(function() if Values[A .. "Auto Rejoin"] then after(2, rejoin) end end))
    pcall(function()
        local po = CoreGui:WaitForChild("RobloxPromptGui", 5):WaitForChild("promptOverlay", 5)
        track(po.ChildAdded:Connect(function(c) if Values[A .. "Auto Rejoin"] and c.Name == "ErrorPrompt" then after(2, rejoin) end end))
    end)

    local hopToken = 0
    local function hop(mode)
        local ok, list = pcall(function()
            return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
        end)
        if not ok or type(list) ~= "table" or not list.data then warn("EXORA: server hop - could not fetch server list"); return end
        local pool = {}
        for _, s in ipairs(list.data) do
            if s.id ~= game.JobId and s.playing and s.maxPlayers and s.playing < s.maxPlayers then pool[#pool + 1] = s end
        end
        if #pool == 0 then warn("EXORA: server hop - no free servers"); return end
        local pickS
        if mode == "Least Players" then
            table.sort(pool, function(a, b) return a.playing < b.playing end); pickS = pool[1]
        else pickS = pool[math.random(#pool)] end
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pickS.id, lp) end)
    end
    local function armHop()
        hopToken = hopToken + 1
        local my, mode = hopToken, Values[A .. "Server Hop"]
        if not mode or mode == "Disabled" then return end
        after(Values[A .. "Hop Delay"] or 30, function()
            if my == hopToken and Values[A .. "Server Hop"] == mode then hop(mode) end
        end)
    end
    ENV.EXORA.OnChanged(A .. "Server Hop", armHop)
    ENV.EXORA.OnChanged(A .. "Hop Delay", armHop)
    task.defer(armHop)
end)()


-- ===================== ESP extras: footstep circles + kill effect (3D rings on the ground) =====================
;(function()
    local Players = game:GetService("Players")
    local lp = Players.LocalPlayer
    local hui = (gethui and gethui()) or CoreGui
    local P = "Visuals/Players/"
    local anchor = workspace.Terrain          -- adornments need a BasePart to hang on; Terrain sits at the origin, so CFrames are world CFrames
    local rings, pool = {}, {}
    local function newAdorn()
        local a = Instance.new("CylinderHandleAdornment")
        a.Adornee, a.AlwaysOnTop, a.ZIndex, a.Height, a.Visible = anchor, true, 1, 0.05, false
        a.Parent = hui
        return a
    end
    local FLAT = CFrame.Angles(math.pi / 2, 0, 0)   -- cylinder axis is local Z; this makes it vertical = a flat disc / an upright beam
    -- kind: "ring" (flat, grows) or "beam" (upright pillar that thins out)
    local function spawn(kind, pos, col, maxR, life, thick, height)
        if #rings > 90 then return end
        local a = table.remove(pool) or newAdorn()
        a.Color3, a.Visible = col, true
        a.Height = kind == "beam" and height or 0.05
        rings[#rings + 1] = { a = a, kind = kind, pos = pos, t0 = os.clock(), life = life, maxR = maxR, thick = thick, h = height or 0 }
    end
    track(RunService.RenderStepped:Connect(function()
        local now = os.clock()
        for i = #rings, 1, -1 do
            local r = rings[i]
            local p = (now - r.t0) / r.life
            if p >= 1 or not r.a.Parent then
                r.a.Visible = false; pool[#pool + 1] = r.a; table.remove(rings, i)
            else
                local a = r.a
                if r.kind == "ring" then
                    local rad = r.maxR * (1 - (1 - p) ^ 2.2)
                    a.Radius, a.InnerRadius = rad, math.max(rad - r.thick, 0)
                    a.CFrame = CFrame.new(r.pos) * FLAT
                else
                    a.Radius, a.InnerRadius = r.maxR * (1 - p * 0.8), 0
                    a.CFrame = CFrame.new(r.pos + Vector3.new(0, r.h / 2, 0)) * FLAT
                end
                a.Transparency = 0.1 + 0.9 * p
            end
        end
    end))

    ENV.EXORA._fx = { spawn = spawn }   -- lets the effects be triggered by hand (testing)
    local state = {}
    local acc = 0
    local function colorOf(plr)
        local objs = ENV.EXORA._esp
        local o = objs and objs[plr]
        return (o and o.lastCol) or Color3.fromRGB(166, 118, 255)
    end
    track(RunService.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 1 / 15 then return end
        acc = 0
        local foot, kill = Values[P .. "Footstep Circles"], Values[P .. "Kill Effect"]
        if not (foot or kill) then return end
        local now = os.clock()
        local cam = workspace.CurrentCamera.CFrame.Position
        local F = ENV.EXORA._f
        local selfEsp = Values[P .. "Self ESP"]
        for _, plr in ipairs(Players:GetPlayers()) do
            local ch = plr.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            local root = ch and ch:FindFirstChild("HumanoidRootPart")
            if hum and root then
                local st = state[plr]
                if not st then st = { dead = hum.Health <= 0 or (F and F.downed(ch)) or false, step = 0, ch = ch }; state[plr] = st end
                if st.ch ~= ch then st.ch = ch; st.dead = false end
                local dead = hum.Health <= 0 or (F and F.downed(ch)) or false
                local dist = (root.Position - cam).Magnitude
                -- kill effect: the moment a player goes down
                if kill and dead and not st.dead and dist < 700 then
                    local gp = root.Position - Vector3.new(0, 2.6, 0)
                    local c = colorOf(plr)
                    spawn("ring", gp, Color3.fromRGB(255, 70, 70), 11, 0.95, 0.5)
                    spawn("ring", gp, Color3.new(1, 1, 1), 7, 0.7, 0.25)
                    spawn("beam", gp, Color3.fromRGB(166, 118, 255), 0.45, 1.1, 0, 15)
                end
                st.dead = dead
                -- footsteps: a small ring every stride while the player is running on the ground
                if foot and not dead and (plr ~= lp or selfEsp) and dist < 220 then
                    local v = root.AssemblyLinearVelocity
                    local sp = Vector3.new(v.X, 0, v.Z).Magnitude
                    if sp > 3 and hum.FloorMaterial ~= Enum.Material.Air and now - st.step > math.clamp(7.5 / sp, 0.25, 0.7) then
                        st.step = now
                        spawn("ring", root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2 - 0.05, 0), colorOf(plr), 2.6, 1.1, 0.22)
                    end
                end
            end
        end
    end))
    track(Players.PlayerRemoving:Connect(function(p) state[p] = nil end))
    track({ Disconnect = function()
        for _, r in ipairs(rings) do pcall(r.a.Destroy, r.a) end
        for _, a in ipairs(pool) do pcall(a.Destroy, a) end
        rings, pool = {}, {}
    end })
end)()

-- ===================== keybinds list: what THIS game adds to the shared Keybinds window (overlays.lua, shown in every game) =====================
;(function()
    local F = ENV.EXORA._f
    local ICON = { ["Silent Aim"] = "crosshair", Aimbot = "crosshair", ["Aimbot lock"] = "check", Triggerbot = "scan", ["Trigger lock"] = "check", Targeting = "radar", ["Switch target"] = "chevron",
        Movement = "gamepad", Fly = "rocket", Noclip = "scan", ESP = "scan", Radar = "radar", Panic = "close", Menu = "gear" }
    local GROUP = { ["Silent Aim"] = "Combat", Aimbot = "Combat", ["Aimbot lock"] = "Combat", Triggerbot = "Combat", ["Trigger lock"] = "Combat", Targeting = "Combat", ["Switch target"] = "Combat",
        Movement = "Movement", Fly = "Movement", Noclip = "Movement", ESP = "System", Radar = "System", Panic = "System", Menu = "System" }
    local GROUPS = { "Combat", "Movement", "System" }
    local function isOn(f)
        local s = f.state
        return f.latched or f.tog or (s ~= nil and s ~= "idle" and s ~= "no gun" and s ~= "reloading")
    end
    local function km(f) local m = f:get("Key Mode"); return m == "Toggle" and "toggle" or m == "Always" and "always" or "hold" end
    local function entries()
        local V = Values
        local list = {}
        local function add(label, key, on, hint, stateText)
            if F.bound(key) then list[#list + 1] = { id = label, key = tostring(key), on = on and true or false, hint = hint, st = stateText } end
        end
        local function stt(f)   -- "LOCKED Name" -> "locked  >  Name" (the player's name keeps its case), other states in lower case
            local s = f.state
            if not s or s == "idle" then return nil end
            local who = s:match("^LOCKED (.+)")
            return who and ("locked  >  " .. who) or s:lower()
        end
        add("Aimbot", F.aim:get("Activation Key"), isOn(F.aim), km(F.aim), stt(F.aim))
        local function md(k, d) local m = V[k] or d; return m:lower() end
        if V["Home/Silent Aim/Enable Silent Aim"] then add("Silent Aim", F.sil:get("Activation Key"), isOn(F.sil), km(F.sil), stt(F.sil)) end
        add("Aimbot lock", F.aim:get("Secondary Key"), F.aim.latched, md("Home/Aimbot/Secondary Mode", "Toggle"))
        add("Triggerbot", F.trig:get("Activation Key"), isOn(F.trig), km(F.trig), stt(F.trig))
        add("Trigger lock", F.trig:get("Secondary Key"), F.trig.latched, md("Home/Triggerbot/Secondary Mode", "Toggle"))
        add("Targeting", F.tgt:get("Activation Key"), F.tgt.latched or (F.target ~= nil), km(F.tgt), F.target and ("target  >  " .. F.target.name) or nil)
        add("Movement", F.mov:get("Activation Key"), isOn(F.mov), km(F.mov))
        add("ESP", F.plr:get("Activation Key"), isOn(F.plr), km(F.plr))
        add("Radar", F.rad:get("Activation Key"), isOn(F.rad), km(F.rad))
        add("Panic", F.bnd:get("Activation Key"), F.suspended(), km(F.bnd), F.suspended() and "everything paused" or nil)
        add("Switch target", V["Targeting/Priority/Switch Target Key"], false, "tap")
        if V["Exploits/Misc/Fly"] then add("Fly", V["Exploits/Misc/Fly Key"], F.exState and F.exState("Fly"), md("Exploits/Misc/Fly Key Mode", "Toggle")) end
        if V["Exploits/Misc/Noclip"] then add("Noclip", V["Exploits/Misc/Noclip Key"], F.exState and F.exState("Noclip"), md("Exploits/Misc/Noclip Key Mode", "Toggle")) end
        add("Menu", V["Settings/Interface/Menu Key"], ENV.EXORA.IsVisible(), md("Settings/Interface/Menu Key Mode", "Toggle"))
        return list
    end

    ENV.EXORA._kb = { entries = entries, down = F.down, icon = ICON, group = GROUP, groups = GROUPS }
end)()

-- ===================== ESP Preview: a panel docked to the menu window (same skin, same scale, moves with it) =====================
;(function()
    local OV = ENV.EXORA_OV
    if not OV then return end
    local Players = game:GetService("Players")
    local lp = Players.LocalPlayer
    local P, Wd = "Visuals/Players/", "Visuals/World/"
    local PW = 266                       -- panel width in menu units (it lives inside Root, so it scales / moves with the menu)
    local SW = PW - 24
    local VIS, HID = Color3.fromRGB(166, 118, 255), Color3.fromRGB(225, 222, 240)   -- the ESP's visible / hidden colours (set from the palette each update)
    local BLACK = Color3.new(0, 0, 0)

    local function stroke(parent, props)   -- strokes inside the preview are plain strokes: keep the menu's neon pass away from them
        local s = new("UIStroke", props, parent); s:SetAttribute("neon", true); return s
    end

    -- ---- the panel: same construction as the menu's own Panel (corner 22, gradient rim, tint, grain, shadow) ----
    local dock = new("Frame", { Name = "EspPreview", BackgroundTransparency = 1, Size = UDim2.new(0, PW, 1, 0), Position = UDim2.new(1, 12, 0, 0),
        Active = true, Visible = false, ZIndex = 1 }, Root)
    corner(dock, 22)
    if A.shadow then
        local sh = new("ImageLabel", { BackgroundTransparency = 1, Image = A.shadow, ImageColor3 = Color3.new(0, 0, 0), ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(100, 100, 156, 156), Size = UDim2.new(1, 128, 1, 128), Position = UDim2.fromOffset(-64, -52), ZIndex = 0 }, dock)
        reg(sh, "ImageTransparency", "shadowT")
    end
    do
        local s = new("UIStroke", { Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, dock)
        reg(s, "Color", "panelStroke"); reg(s, "Transparency", "panelStrokeT")
        new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62),
            NumberSequenceKeypoint.new(0.18, 0.86), NumberSequenceKeypoint.new(0.4, 0.95), NumberSequenceKeypoint.new(1, 0.97) }), Rotation = 45 }, s)
    end
    local fx = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 1 }, dock)
    corner(fx, 22)
    local tint = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, fx)
    corner(tint, 22); reg(tint, "BackgroundColor3", "tint"); reg(tint, "BackgroundTransparency", "tintT")
    new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)) }),
        Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) }), Rotation = 90 }, tint)
    if A.grain then
        local g = new("ImageLabel", { BackgroundTransparency = 1, Image = A.grain, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(256, 256),
            Size = UDim2.fromScale(1, 1), ImageColor3 = Color3.new(1, 1, 1), ZIndex = 3 }, fx)
        corner(g, 22); reg(g, "ImageTransparency", "grainT")
    end
    local content = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, dock)

    -- ---- header: icon + title, 2D / 3D pills (menu tab style), close ----
    local hico = icon(content, "scan", 16, "text"); hico.Position = UDim2.fromOffset(26, 25); hico.ZIndex = 5
    local title = OV.lbl(content, 12, "text", Enum.FontWeight.SemiBold, { Position = UDim2.fromOffset(40, 17), Text = "ESP Preview", ZIndex = 5 })
    local pillOn = {}   -- which of the 2D / 3D pills is selected (read by the theme wave, so the right one stays highlighted after a theme change)
    local function pill(txt, w, xr)
        local b = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xr, 0, 25), Size = UDim2.fromOffset(w, 22), ZIndex = 5 }, content)
        local rim = tabPill(b)
        local t = OV.lbl(b, 11, "text", Enum.FontWeight.SemiBold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Text = txt, ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center })
        reg(t, "TextColor3", function() return pillOn[b] and THEMES[getMode()].tabTextOn or THEMES[getMode()].tabText end)
        return b, t, rim
    end
    local btnClose = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0, 25), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, ZIndex = 5 }, content)
    local cico, cprop = icon(btnClose, "close", 11, "sub"); cico.Position = UDim2.fromScale(0.5, 0.5); cico.ZIndex = 6
    btnClose.MouseEnter:Connect(function() cico[cprop] = THEMES[getMode()].purple end)
    btnClose.MouseLeave:Connect(function() cico[cprop] = THEMES[getMode()].sub end)
    local btn3, btn3T, rim3 = pill("3D", 34, -40)
    local btn2, btn2T, rim2 = pill("2D", 34, -78)
    local function setMode(m) Values["Settings/Overlay/Preview Mode"] = m; if ENV.EXORA._save then ENV.EXORA._save() end end
    btn2.MouseButton1Click:Connect(function() setMode("2D") end)
    btn3.MouseButton1Click:Connect(function() setMode("3D") end)
    btnClose.MouseButton1Click:Connect(function() Values["Settings/Overlay/Show ESP Preview"] = false; if ENV.EXORA._save then ENV.EXORA._save() end end)

    -- drag grip + docking: drop it on the highlighted zones at the menu's right / left edge to attach it, anywhere else to leave it there
    local pgrip = OV.gripBtn(content); pgrip.AnchorPoint = Vector2.new(0.5, 0.5); pgrip.Position = UDim2.fromOffset(PW - 134, 25)
    local pw = OV.drag(dock, pgrip, "Preview", pgrip, { zones = { "right", "left" }, dockKey = "Settings/Overlay/Preview Dock", defDock = "Right" })
    -- a free position is kept RELATIVE TO THE MENU (in menu units): move the menu and the preview goes with it
    function pw.toSaved(p) return Vector2.new((p.X - getWinTL().X) / getUI(), (p.Y - getWinTL().Y) / getUI()) end
    function pw.fromSaved(s) return Vector2.new(getWinTL().X + s.X * getUI(), getWinTL().Y + s.Y * getUI()) end
    pw.relative = true
    function pw.place(x, y, follow)   -- GUI-space top-left -> position inside the menu (menu units); the panel stays a child of the menu
        local vp, sz = OV.gui.AbsoluteSize, dock.AbsoluteSize
        if not follow then   -- only while you drag it: keep the grip on the screen. Docked / relative: it simply goes with the menu
            x = math.clamp(x, 0, math.max(vp.X - sz.X, 0)); y = math.clamp(y, 0, math.max(vp.Y - sz.Y, 0))
        end
        dock.Position = UDim2.fromOffset(math.floor((x - getWinTL().X) / getUI() + 0.5), math.floor((y - getWinTL().Y) / getUI() + 0.5))
    end

    -- ---- stage: the same "row" look as the settings rows ----
    local stage = new("Frame", { Position = UDim2.fromOffset(12, 46), Size = UDim2.fromOffset(SW, 200), ClipsDescendants = true, ZIndex = 5 }, content)
    corner(stage, 14); reg(stage, "BackgroundColor3", "row"); reg(stage, "BackgroundTransparency", "rowT")
    local ss = stroke(stage, { Thickness = 1 }); reg(ss, "Color", "rowStroke"); reg(ss, "Transparency", "rowStrokeT")

    -- ---- your skin: full-body thumbnail (2D) and a live, dressed clone of your character (3D) ----
    local body2d = new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(200, 200), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6, Visible = false }, stage)
    local vpf = new("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6, Visible = false,
        Ambient = Color3.fromRGB(190, 190, 200), LightColor = Color3.fromRGB(150, 150, 150), LightDirection = Vector3.new(-0.3, -0.6, -0.8) }, stage)
    local vcam = Instance.new("Camera"); vcam.FieldOfView = 25; vcam.Parent = vpf; vpf.CurrentCamera = vcam
    -- the figure lives in a WorldModel: a bare ViewportFrame never steps animations, so an emote would "play" without moving a joint
    local world = Instance.new("WorldModel"); world.Parent = vpf
    -- highlight outline: Roblox's Highlight does not draw inside a ViewportFrame, so the outline is a slightly bigger flat-coloured copy
    -- of the figure in a second ViewportFrame BEHIND the real one: only its rim shows round the silhouette
    local vpf2 = new("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, Visible = false,
        Ambient = Color3.new(1, 1, 1), LightColor = Color3.new(0, 0, 0) }, stage)
    local vcam2 = Instance.new("Camera"); vcam2.FieldOfView = 25; vcam2.Parent = vpf2; vpf2.CurrentCamera = vcam2
    local world2 = Instance.new("WorldModel"); world2.Parent = vpf2
    local hlModel, hlFor, hlColor
    -- The 3D figure is NOT the live character: it is a cached, dressed copy that only gets refreshed from a *healthy* character.
    -- When you die (ragdoll / K.O / respawn gap) the old copy simply stays, so the little man never goes invisible.
    -- If there is no copy yet (e.g. you opened the menu while dead) one is built from your Roblox avatar instead.
    local model, modelFor
    local fallbackBusy, fallbackAt = false, 0
    local function healthy(ch)
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local root, head = ch and ch:FindFirstChild("HumanoidRootPart"), ch and ch:FindFirstChild("Head")
        if not (hum and root and head and hum.Health > 0) then return false end
        local F = ENV.EXORA._f
        if F and F.downed(ch) then return false end
        return (root.Position - head.Position).Magnitude < 6 and root.AssemblyLinearVelocity.Magnitude < 60
    end
    local function prepModel(c)
        -- the Humanoid stays: without it the shirt / pants / jacket do not render
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("BillboardGui") or d:IsA("Highlight") then d:Destroy() end
        end
        for _, n in ipairs({ "Hitbox", "BodyEffects", "FULLY_LOADED_CHAR", "RagdollConstraints", "RagdollCollision", "COMPart" }) do
            local x = c:FindFirstChild(n); if x then x:Destroy() end
        end
        for _, d in ipairs(c:GetChildren()) do if d:IsA("Tool") then d:Destroy() end end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not (root and c:FindFirstChild("Head")) then return false end
        -- only the root is anchored: the other parts hang off it through their joints, so an animation (the emote) can pose them
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.Anchored = (p == root); p.CanCollide = false; p.CanQuery = false; p.CastShadow = false end
        end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
        c.PrimaryPart = root
        return true
    end
    local stopEmote
    local function swapModel(c, owner)
        if model then stopEmote(); model:Destroy() end
        c.Parent = world
        model, modelFor = c, owner
    end
    local function buildModel(ch)
        local prev = ch.Archivable; ch.Archivable = true
        local ok, c = pcall(function() return ch:Clone() end)
        ch.Archivable = prev
        if not ok or not c then return end
        if not prepModel(c) then c:Destroy(); return end
        swapModel(c, ch)
    end
    local function buildFallback()
        if fallbackBusy or os.clock() - fallbackAt < 10 then return end
        fallbackBusy = true
        task.spawn(function()
            local ok, m = pcall(function()
                local desc = Players:GetHumanoidDescriptionFromUserId(lp.UserId)
                return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
            end)
            if ok and m and not model and prepModel(m) then swapModel(m, "avatar") elseif m then m:Destroy() end
            fallbackBusy, fallbackAt = false, os.clock()
        end)
    end

    -- ---- emote: any Roblox animation / emote asset id, played on the 3D figure (optional) ----
    local emTrack, emoteStatus, wantEmote = nil, "", false
    function stopEmote()
        if emTrack then pcall(function() emTrack:Stop(0.1) end); emTrack = nil end
    end
    local function loadTrack(an, animId)
        local a = Instance.new("Animation"); a.AnimationId = animId
        local ok, tr = pcall(function() return an:LoadAnimation(a) end)
        if not ok or not tr then return nil end
        local t0 = os.clock()
        while tr.Length == 0 and os.clock() - t0 < 4 do RunService.Heartbeat:Wait() end   -- Length stays 0 when the asset cannot be loaded
        if tr.Length == 0 then return nil end
        return tr
    end
    local function playEmote(raw)
        stopEmote()
        local id = tostring(raw or ""):match("%d+")
        wantEmote = id ~= nil
        if not id then emoteStatus = "enter an animation id"; return end
        if not model then emoteStatus = "figure is not ready"; return end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum then emoteStatus = "this rig has no humanoid"; return end
        local an = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
        emoteStatus = "loading " .. id .. " ..."
        local mine = model
        task.spawn(function()
            local tr = loadTrack(an, "rbxassetid://" .. id)
            if not tr then   -- catalog "Emote" assets: fetch the asset and register its keyframes
                local okk, objs = pcall(function() return game:GetObjects("rbxassetid://" .. id) end)
                if okk and objs then
                    for _, o in ipairs(objs) do
                        local ks = o:IsA("KeyframeSequence") and o or o:FindFirstChildWhichIsA("KeyframeSequence", true)
                        if ks then
                            local okh, hash = pcall(function() return game:GetService("KeyframeSequenceProvider"):RegisterKeyframeSequence(ks) end)
                            if okh and hash then tr = loadTrack(an, hash) end
                            break
                        end
                    end
                end
            end
            if model ~= mine then return end   -- the figure was swapped meanwhile
            if not tr then emoteStatus = "can't load " .. id .. " (not playable here)"; return end
            tr.Looped = true; tr.Priority = Enum.AnimationPriority.Action4
            tr:Play(0.15)
            emTrack = tr; emoteStatus = "playing " .. id
        end)
    end
    local thumbDone = false
    local function loadThumb()
        thumbDone = true
        task.spawn(function()
            local ok, img = pcall(function() return Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.AvatarThumbnail, Enum.ThumbnailSize.Size420x420) end)
            if ok and img then body2d.Image = img end
        end)
    end

    -- ---- esp pieces ----
    local function frame(z, round) local f = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = z or 9, Visible = false }, stage); if round then corner(f, round) end; return f end
    local fill = frame(8)
    local boxO, boxC = {}, {}
    for i = 1, 8 do boxO[i] = frame(9); boxO[i].BackgroundColor3 = BLACK; boxC[i] = frame(10) end
    local cubeO, cubeC = {}, {}
    for i = 1, 12 do
        cubeO[i] = frame(9); cubeO[i].BackgroundColor3 = BLACK; cubeO[i].AnchorPoint = Vector2.new(0.5, 0.5)
        cubeC[i] = frame(10); cubeC[i].AnchorPoint = Vector2.new(0.5, 0.5)
    end
    local function lbl(size, z, center)
        local t = OV.lbl(stage, size, "text", Enum.FontWeight.Medium, { ZIndex = z or 12, Visible = false, BackgroundColor3 = BLACK, BackgroundTransparency = 1 })
        new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3) }, t)
        t.AnchorPoint = center and Vector2.new(0.5, 0) or Vector2.new(0, 0)
        return t
    end
    local nameL, distL, equipL, visL, flagL, hpL = lbl(13, 12, true), lbl(12, 12, true), lbl(12, 12, true), lbl(12, 12, false), lbl(11, 12, false), lbl(11, 12, true)
    local grad = new("UIGradient", {}, nameL)
    local avatar = new("ImageLabel", { BackgroundColor3 = Color3.fromRGB(40, 44, 60), Size = UDim2.fromOffset(22, 22), ZIndex = 11, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5) }, stage)
    corner(avatar)
    local ring = stroke(avatar, { Thickness = 1.5 })
    task.spawn(function()
        local ok, img = pcall(function() return Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48) end)
        if ok and img then avatar.Image = img end
    end)
    local hpBg, hpFill, arBg, arFill = frame(10), frame(11), frame(10), frame(11)
    hpBg.BackgroundColor3, arBg.BackgroundColor3, arFill.BackgroundColor3 = BLACK, BLACK, Color3.fromRGB(70, 160, 255)
    -- the rest of the player ESP pieces: bar gradients, image glow / gradient fill, highlight outline, tool icon
    local hpGrad = new("UIGradient", { Rotation = 90, Enabled = false }, hpFill)
    local arGrad = new("UIGradient", { Rotation = 90, Enabled = false }, arFill)
    local fillGrad = new("UIGradient", { Rotation = 90, Enabled = false }, fill)
    local fillStroke = stroke(fill, { Thickness = 4, Enabled = false })
    local hlF = frame(7, 8); hlF.BackgroundTransparency = 0.9
    local hlStroke = stroke(hlF, { Thickness = 2, Transparency = 0.2 })
    local icoF = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 24), ZIndex = 11, Visible = false, ScaleType = Enum.ScaleType.Fit }, stage)
    local icoBox = frame(11, 5); icoBox.Size = UDim2.fromOffset(24, 24); icoBox.BackgroundTransparency = 1
    local icoStroke = stroke(icoBox, { Thickness = 1.5 })
    local function ringIcon()
        local r = frame(12, true); r.BackgroundTransparency = 1; r.Size = UDim2.fromOffset(9, 9); r.AnchorPoint = Vector2.new(0.5, 0.5)
        local s = stroke(r, { Thickness = 1 })
        local d = frame(12, true); d.Size = UDim2.fromOffset(3, 3); d.AnchorPoint = Vector2.new(0.5, 0.5)
        return r, s, d
    end
    local dIco, dIcoS, dDot = ringIcon()
    local eye, eyeS, eyeDot = ringIcon()
    local slash = frame(13); slash.Size = UDim2.fromOffset(12, 1.5); slash.AnchorPoint = Vector2.new(0.5, 0.5); slash.Rotation = -45
    local headO, headC = frame(11, true), frame(12, true)
    headO.BackgroundColor3 = BLACK
    for _, h in ipairs({ headO, headC }) do h.AnchorPoint = Vector2.new(0.5, 0.5) end

    -- footer: visible / behind-a-wall switch, same control look as the menu
    local sw = new("TextButton", { Position = UDim2.fromOffset(12, 250), Size = UDim2.fromOffset(SW, 28), ZIndex = 5 }, content)
    corner(sw, 10); reg(sw, "BackgroundColor3", "ctrl"); reg(sw, "BackgroundTransparency", "ctrlT")
    local sws = stroke(sw, { Thickness = 1 }); reg(sws, "Color", "ctrlStroke"); reg(sws, "Transparency", "ctrlStrokeT")
    local swT = OV.lbl(sw, 11, "text", Enum.FontWeight.Medium, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center })
    local previewVis = true
    sw.MouseButton1Click:Connect(function() previewVis = not previewVis end)

    -- emote row (Settings -> Overlay -> Preview Emote): a Roblox animation / emote asset id + play / stop, same control look as the menu
    local emoteRow = new("Frame", { Size = UDim2.fromOffset(SW, 28), ZIndex = 5, Visible = false }, content)
    corner(emoteRow, 10); reg(emoteRow, "BackgroundColor3", "ctrl"); reg(emoteRow, "BackgroundTransparency", "ctrlT")
    local ers = stroke(emoteRow, { Thickness = 1 }); reg(ers, "Color", "ctrlStroke"); reg(ers, "Transparency", "ctrlStrokeT")
    local ebox = new("TextBox", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -62, 1, 0), TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, PlaceholderText = "Roblox animation / emote id", ClearTextOnFocus = false, ZIndex = 6,
        Text = Values["Overlay/EmoteId"] or "" }, emoteRow)
    setFont(ebox, Enum.FontWeight.Medium); reg(ebox, "TextColor3", "text"); reg(ebox, "PlaceholderColor3", "sub")
    local playBtn = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(46, 20), ZIndex = 6 }, emoteRow)
    corner(playBtn, 8); reg(playBtn, "BackgroundColor3", "accent")
    local playT = OV.lbl(playBtn, 11, "accentInk", Enum.FontWeight.SemiBold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Text = "Play", ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Center })
    local statusL = OV.lbl(stage, 10, "sub", Enum.FontWeight.Medium, { Position = UDim2.new(0, 8, 1, -17), ZIndex = 14, Visible = false })
    local replay = false
    ENV.EXORA._pv = { healthy = healthy, model = function() return model end, play = playEmote, stop = stopEmote,
        status = function() return emoteStatus, emTrack ~= nil end }   -- test hooks
    local function commitEmote()
        Values["Overlay/EmoteId"] = ebox.Text:match("%d+") or ""
        if ENV.EXORA._save then ENV.EXORA._save() end
    end
    ebox.FocusLost:Connect(function(enter) commitEmote(); if enter then playEmote(ebox.Text) end end)
    playBtn.MouseButton1Click:Connect(function()
        commitEmote()
        if emTrack then stopEmote(); wantEmote = false; emoteStatus = "stopped" else playEmote(ebox.Text) end
    end)

    local function fontFace(name)
        if name == "System" then return Font.fromEnum(Enum.Font.Arial) end
        if name == "Plex" then return Font.fromEnum(Enum.Font.SourceSans) end
        if name == "Monospace" then return Font.fromEnum(Enum.Font.RobotoMono) end
        return Font.new("rbxasset://fonts/families/Roboto.json", Enum.FontWeight.Medium)
    end
    local function place(f, x, y, w, h)
        f.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
        if w then f.Size = UDim2.fromOffset(math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5))) end
    end
    local function setSeg(i, x, y, w, h, col)
        place(boxO[i], x - 1, y - 1, w + 2, h + 2); boxO[i].Visible = true
        place(boxC[i], x, y, w, h); boxC[i].BackgroundColor3 = col; boxC[i].Visible = true
    end
    local function lineFrame(f, a, b, th, col)
        local d = b - a
        f.Position = UDim2.fromOffset(math.floor((a.X + b.X) / 2), math.floor((a.Y + b.Y) / 2))
        f.Size = UDim2.fromOffset(math.max(1, math.floor(d.Magnitude + 0.5)), th)
        f.Rotation = math.deg(math.atan2(d.Y, d.X))
        if col then f.BackgroundColor3 = col end
        f.Visible = true
    end
    local CUBE_EDGES = { { 1, 2 }, { 2, 4 }, { 4, 3 }, { 3, 1 }, { 5, 6 }, { 6, 8 }, { 8, 7 }, { 7, 5 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }
    local shown, slide = false, 0

    local function setPill(b, t, rim, on)
        if pillOn[b] == on then return end
        pillOn[b] = on
        b.BackgroundTransparency = on and 0 or 1
        rim.Enabled = on
        t.TextColor3 = on and THEMES[getMode()].tabTextOn or THEMES[getMode()].tabText
    end

    local pvFor, pvKey   -- which model / tint the preview parts were last painted for
    local function update(now)
        local _, _, _, _, page, tab, vis = ENV.EXORA.Win()
        local pg = PAGES[page]
        local V = Values
        local show = vis and V["Settings/Overlay/Show ESP Preview"] ~= false and pg and pg.name == "Visuals" and pg.tabs[tab]
            and pg.tabs[tab].name == "Players"
        if not show then
            if shown then shown = false; dock.Visible = false end
            return
        end
        if not shown then shown = true; dock.Visible = true end
        OV.at(pw, getWinTL().X + getW() * getUI() + 12, getWinTL().Y)   -- docked: follows the menu; free: stays where you left it

        local mode3d = (V["Settings/Overlay/Preview Mode"] or "3D") == "3D"
        local emoteOn = V["Settings/Overlay/Preview Emote"] and mode3d and true or false
        -- geometry follows the menu height (the emote row takes 34 more when it is on)
        local SH = math.max(150, getH() - 46 - 12 - 28 - 10 - (emoteOn and 34 or 0))
        stage.Size = UDim2.fromOffset(SW, SH)
        emoteRow.Visible = emoteOn
        emoteRow.Position = UDim2.fromOffset(12, 46 + SH + 8)
        sw.Position = UDim2.fromOffset(12, 46 + SH + 10 + (emoteOn and 34 or 0))
        if not emoteOn and (emTrack or emoteStatus ~= "") then stopEmote(); emoteStatus = "" end
        if emoteOn and replay and wantEmote then replay = false; playEmote(ebox.Text) end
        statusL.Visible = emoteOn and emoteStatus ~= ""
        statusL.Text = emoteStatus
        playT.Text = emTrack and "Stop" or "Play"
        setPill(btn2, btn2T, rim2, not mode3d); setPill(btn3, btn3T, rim3, mode3d)
        if V[P .. "Visible Palette"] == "Classic" then VIS, HID = Color3.fromRGB(70, 255, 70), Color3.fromRGB(255, 55, 55)
        else VIS, HID = Color3.fromRGB(166, 118, 255), Color3.fromRGB(225, 222, 240) end

        -- the preview shows the player ESP (Visuals / Players): box, name, image, health / armor bars, health text, tool text, chams / material
        local on = V[P .. "ESP Enabled"]
        local function pc(name) return colorFrom(V[P .. name]) end
        local showBox = on and V[P .. "Box"]
        local showName = on and V[P .. "Name"]
        local showDist, showStat = false, false
        local showEquip, showHp = on and V[P .. "Tool Text"], on and V[P .. "Health Bar"]
        local showAr, showHT = on and V[P .. "Armor Bar"], on and V[P .. "Health Text"]
        local visCheck, pfp, headDot, fillBox = false, false, false, on and V[P .. "Image"]
        local gradText, bgOn, anim = false, false, "None"
        local speed, tsize = 1, 13
        local font = fontFace(V[P .. "Main Font"] or "Plex")
        local cmode, style = "Team", "Full"
        local thick = 1
        swT.Text = previewVis and "Player is visible  -  click to switch" or "Player is behind a wall  -  click to switch"

        local col = pc("Box Color")

        -- the figure always fills the same rectangle, like a real ESP box
        local cx, cy = SW / 2, SH / 2 + 6
        local bh = math.min(SH * 0.6, 190)
        local bw = bh * 0.56
        local bx, by = cx - bw / 2, cy - bh / 2

        local camCF, fovT
        if mode3d then
            body2d.Visible = false
            local ch = lp.Character
            if ch ~= modelFor and healthy(ch) then buildModel(ch); replay = true end   -- only a healthy character is ever copied
            if not model then buildFallback() end
            vpf.Visible = model ~= nil
            if model then
                local ang = math.pi + (V["Settings/Overlay/Preview Spin"] ~= false and now * 0.7 or 0.35)
                model:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, ang, 0))
                -- chams / material tint the preview model (and put the original look back when they are turned off)
                local pv = ENV.EXORA._pvOrig or setmetatable({}, { __mode = "k" }); ENV.EXORA._pvOrig = pv
                local tintOn = on and V[P .. "Material"]
                local tcol = pc("Material Color")
                -- walking the whole model 30 times a second is wasteful: only when the model or the tint settings changed
                local tkey = tostring(tintOn) .. "|" .. tostring(tcol) .. "|" .. tostring(V[P .. "Material"]) .. "|" .. tostring(V[P .. "Material Type"])
                if pvFor ~= model or pvKey ~= tkey then
                    pvFor, pvKey = model, tkey
                    for _, d in ipairs(model:GetDescendants()) do
                        if d:IsA("BasePart") then
                            if tintOn then
                                if not pv[d] then pv[d] = { d.Color, d.Material } end
                                d.Color = tcol
                                if V[P .. "Material"] then d.Material = (V[P .. "Material Type"] == "forcefield") and Enum.Material.ForceField or Enum.Material.Neon end
                            elseif pv[d] then d.Color, d.Material = pv[d][1], pv[d][2]; pv[d] = nil end
                        end
                    end
                end
                local studsV = SH / bh * 5.8
                local D = studsV / (2 * math.tan(math.rad(12.5)))
                camCF = CFrame.lookAt(Vector3.new(0, 0.2, D), Vector3.new(0, 0.2, 0))
                vcam.CFrame = camCF
                fovT = math.tan(math.rad(12.5))
                -- highlight outline copy (see vpf2)
                if on and V[P .. "Highlight"] then
                    if hlFor ~= model or not (hlModel and hlModel.Parent) then
                        if hlModel then pcall(hlModel.Destroy, hlModel) end
                        hlModel, hlFor, hlColor = nil, model, nil
                        local prev = model.Archivable; model.Archivable = true
                        local okc, cl = pcall(function() return model:Clone() end)
                        model.Archivable = prev
                        if okc and cl then
                            for _, d in ipairs(cl:GetDescendants()) do
                                if d:IsA("BasePart") then d.Material, d.CastShadow = Enum.Material.Neon, false
                                elseif d:IsA("SurfaceAppearance") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("Decal") or d:IsA("Texture") then d:Destroy() end
                            end
                            cl.Parent = world2; hlModel = cl
                            pcall(function() cl:ScaleTo(1.12) end)
                        end
                    end
                    if hlModel then
                        local oc = pc("Highlight Outline Color")
                        if hlColor ~= oc then
                            hlColor = oc
                            for _, d in ipairs(hlModel:GetDescendants()) do if d:IsA("BasePart") then d.Color = oc end end
                        end
                        hlModel:PivotTo(model:GetPivot())
                        vcam2.CFrame = camCF; vpf2.Visible = true
                    end
                else vpf2.Visible = false end
            end
        else
            vpf.Visible, vpf2.Visible = false, false
            if not thumbDone then loadThumb() end
            body2d.Visible = true
            body2d.Size = UDim2.fromOffset(bh / 0.86, bh / 0.86)
            body2d.Position = UDim2.fromOffset(cx, cy)
        end

        local use3d = mode3d and style == "3D" and model ~= nil
        for i = 1, 8 do boxO[i].Visible = false; boxC[i].Visible = false end
        for i = 1, 12 do cubeO[i].Visible = false; cubeC[i].Visible = false end
        if showBox and use3d then
            local pivot = model:GetPivot()
            local pts, k = {}, 0
            for _, sx in ipairs({ -1.7, 1.7 }) do for _, sy in ipairs({ -3.0, 2.9 }) do for _, sz in ipairs({ -1.1, 1.1 }) do
                k = k + 1
                local v = camCF:PointToObjectSpace((pivot * CFrame.new(sx, sy, sz)).Position)
                local z = -v.Z
                pts[k] = Vector2.new((v.X / (z * fovT * (SW / SH)) * 0.5 + 0.5) * SW, (0.5 - v.Y / (z * fovT) * 0.5) * SH)
            end end end
            for i, e in ipairs(CUBE_EDGES) do
                lineFrame(cubeO[i], pts[e[1]], pts[e[2]], thick + 2, BLACK)
                lineFrame(cubeC[i], pts[e[1]], pts[e[2]], thick, col)
            end
        elseif showBox then
            if style == "Corner" then
                local c = math.max(8, math.min(bw, bh * 0.5) * 0.3)
                setSeg(1, bx, by, c, thick, col); setSeg(2, bx, by, thick, c, col)
                setSeg(3, bx + bw - c, by, c, thick, col); setSeg(4, bx + bw - thick, by, thick, c, col)
                setSeg(5, bx + bw - c, by + bh - thick, c, thick, col); setSeg(6, bx + bw - thick, by + bh - c, thick, c, col)
                setSeg(7, bx, by + bh - thick, c, thick, col); setSeg(8, bx, by + bh - c, thick, c, col)
            else
                -- full rectangle (same as the in-game box): colour line over a dark outline
                setSeg(1, bx, by, bw, thick, col); setSeg(2, bx + bw - thick, by, thick, bh, col)
                setSeg(3, bx, by + bh - thick, bw, thick, col); setSeg(4, bx, by, thick, bh, col)
                local oc = pc("Box Outline Color")
                for i = 1, 4 do boxO[i].BackgroundColor3 = oc end
            end
        end
        fill.Visible = fillBox and true or false
        fillGrad.Enabled, fillStroke.Enabled = false, false
        if fill.Visible then
            place(fill, bx, by, bw, bh)
            local ic, op, st_ = pc("Image Color"), (V[P .. "Image Opacity"] or 15) / 100, V[P .. "Image Style"] or "glow"
            fill.BackgroundColor3 = ic
            if st_ == "glow" then
                fill.BackgroundTransparency = 1
                fillStroke.Enabled, fillStroke.Color, fillStroke.Transparency = true, ic, math.clamp(1 - op - 0.2, 0, 1)
            elseif st_ == "fill" then
                fill.BackgroundTransparency = math.clamp(1 - op, 0, 1)
            else   -- gradient fill: solid at the top, fading out downwards
                fill.BackgroundTransparency = 0
                fillGrad.Enabled = true
                fillGrad.Transparency = NumberSequence.new(math.clamp(1 - op, 0, 1), 1)
            end
        end
        -- highlight: an outline round the figure in the picked colours
        hlF.Visible = on and V[P .. "Highlight"] and not mode3d and true or false   -- 2D picture: a rounded frame; 3D uses the outline copy
        if hlF.Visible then
            place(hlF, bx - 5, by - 5, bw + 10, bh + 10)
            hlF.BackgroundColor3, hlStroke.Color = pc("Highlight Fill Color"), pc("Highlight Outline Color")
        end

        local function fmt(t, text, size, x, y, color)
            t.Text, t.TextSize, t.FontFace = text, size, font
            t.TextColor3 = color
            t.BackgroundTransparency = bgOn and 0.45 or 1
            t.Position = UDim2.fromOffset(math.floor(x), math.floor(y)); t.Visible = true
        end
        local nameY = by - tsize - 6
        if showName then
            local nc = pc("Name Color")
            fmt(nameL, V[P .. "Use Display Name"] and lp.DisplayName or lp.Name, tsize, cx, nameY, nc)
            if gradText then nameL.TextColor3 = Color3.new(1, 1, 1) end
            local tr = 0
            if anim == "Pulse" then tr = 0.4 * (1 - (0.6 + 0.4 * math.sin(now * speed * 4))) elseif anim == "Blink" then tr = math.sin(now * speed * 5) > -0.2 and 0 or 0.75 end
            nameL.TextTransparency = tr
            local h, s, v = nc:ToHSV()
            grad.Enabled = gradText and true or false
            grad.Color = ColorSequence.new(nc, Color3.fromHSV((h + 0.2) % 1, math.max(s, 0.4), v))
            nameL.Position = UDim2.fromOffset(math.floor(cx), math.floor(nameY + (anim == "Wave" and math.sin(now * speed * 5) * 2.5 or 0)))
        else nameL.Visible = false end
        -- the avatar is its own toggle (Visuals -> Players -> Profile Picture)
        avatar.Visible = pfp and true or false
        if avatar.Visible then place(avatar, cx, (showName and nameY or by - 4) - 14); ring.Color = col end

        hpBg.Visible, hpFill.Visible = showHp and true or false, showHp and true or false
        arBg.Visible, arFill.Visible = showAr and true or false, showAr and true or false
        if showHp then
            local f = 0.62
            place(hpBg, bx - 8, by - 1, 4, bh + 2); place(hpFill, bx - 7, by + bh * (1 - f), 2, bh * f)
            hpFill.BackgroundColor3, hpBg.BackgroundColor3 = pc("Health Color"), pc("Health Outline Color")
            hpGrad.Enabled = V[P .. "Health Gradient"] and true or false
            if hpGrad.Enabled then hpGrad.Color = ColorSequence.new(pc("Health Gradient Color"), pc("Health Color")); hpFill.BackgroundColor3 = Color3.new(1, 1, 1) end
        end
        if showAr then
            local ax = bx - 8 - (showHp and 5 or 0)
            place(arBg, ax, by - 1, 4, bh + 2); place(arFill, ax + 1, by + bh * 0.3, 2, bh * 0.7)
            arFill.BackgroundColor3, arBg.BackgroundColor3 = pc("Armor Color"), pc("Armor Outline Color")
            arGrad.Enabled = V[P .. "Armor Gradient"] and true or false
            if arGrad.Enabled then arGrad.Color = ColorSequence.new(pc("Armor Gradient Color"), pc("Armor Color")); arFill.BackgroundColor3 = Color3.new(1, 1, 1) end
        end
        if showHT then fmt(hpL, "62", 11, bx - (showHp and 21 or 11) - (showAr and 5 or 0), by + bh * 0.38 - 7, pc("Health Text Color")) else hpL.Visible = false end

        local ly = by + bh + 3
        local step = tsize - 1 + (V[P .. "Label Spacing"] or 35) * 0.04
        if showEquip then fmt(equipL, (V[P .. "Text Case"] == "uppercase") and "REVOLVER" or "revolver", 11, cx, ly, pc("Tool Text Color")); ly = ly + step else equipL.Visible = false end
        -- tool icon under the tool text: the real tool picture when it has one, otherwise an outlined placeholder
        local showIco = on and V[P .. "Tool Icon"]
        icoF.Visible, icoBox.Visible = false, false
        if showIco then
            local tool = (lp.Character and lp.Character:FindFirstChildOfClass("Tool")) or (lp:FindFirstChild("Backpack") and lp.Backpack:FindFirstChildOfClass("Tool"))
            local icol = pc("Tool Icon Color")
            if tool and tool.TextureId ~= "" then
                icoF.Image, icoF.ImageColor3, icoF.Visible = tool.TextureId, icol, true
                icoF.Position = UDim2.fromOffset(math.floor(cx - 12), math.floor(ly))
            else
                icoBox.Visible, icoStroke.Color = true, icol
                icoBox.Position = UDim2.fromOffset(math.floor(cx - 12), math.floor(ly))
            end
        end
        local dcol = visCheck and col or Color3.fromRGB(200, 200, 210)
        dIco.Visible, dDot.Visible = showDist and true or false, showDist and true or false
        if showDist then
            fmt(distL, "18m", tsize - 1, cx, ly, dcol)
            local ix, iy = cx + 14 + tsize * 0.55, ly + (tsize - 1) * 0.6 + 1
            place(dIco, ix, iy); place(dDot, ix, iy)
            dIcoS.Color, dDot.BackgroundColor3 = dcol, dcol
        else distL.Visible = false end

        local vcol = previewVis and VIS or HID
        if visCheck then
            fmt(visL, previewVis and "Visible" or "Invisible", tsize - 1, bx + bw + 6, by + bh * 0.35, vcol)
            local ix, iy = bx + bw + 14 + (previewVis and 38 or 46) * (tsize - 1) / 12, by + bh * 0.35 + (tsize - 1) * 0.6 + 2
            eye.Visible, eyeDot.Visible = true, previewVis
            place(eye, ix, iy); place(eyeDot, ix, iy); eyeS.Color, eyeDot.BackgroundColor3 = vcol, vcol
            slash.Visible = not previewVis
            if slash.Visible then place(slash, ix, iy); slash.BackgroundColor3 = vcol end
        else visL.Visible, eye.Visible, eyeDot.Visible, slash.Visible = false, false, false, false end
        if showStat then fmt(flagL, "AFK", tsize - 2, bx + bw + 6, by, Color3.fromRGB(200, 200, 210)) else flagL.Visible = false end

        headO.Visible, headC.Visible = headDot and true or false, headDot and true or false
        if headDot then place(headO, cx, by + 20); place(headC, cx, by + 20); headO.Size = UDim2.fromOffset(9, 9); headC.Size = UDim2.fromOffset(7, 7); headC.BackgroundColor3 = col end
    end

    local acc = 0
    track(RunService.RenderStepped:Connect(function(dt)
        acc = acc + dt
        if acc < 1 / 30 then return end
        acc = 0
        local ok, e = pcall(update, os.clock())
        if not ok then warn("EXORA preview: " .. tostring(e)) end
    end))
end)()
end

-- ---------------------------------------------------------------- loader window + start
local L = EXORA.Loader.new({ title = "exora", minTime = 4.4 })   -- minTime: the window stays at least this long
local steps = {
    { "Checking executor", function()
        return "Executor: " .. table.concat({ identifyexecutor and identifyexecutor() or "unknown" }, " ")
    end, 0.5 },

    { "Checking functions", function()
        for _, fn in ipairs({ "writefile", "readfile", "isfile", "getcustomasset", "makefolder" }) do
            if not ENV[fn] then L:Log("Missing: " .. fn .. " (icons may be off)", "warn", nil, 0.2) end
        end
        return "Environment OK"
    end, 0.4 },

    { "Preparing interface...", nil, 0.6 },
}

-- progress 0 -> 28 % for the steps, then the menu builds (it logs its own asset / build lines into L) and opens when the loader finishes
if L:Run(steps, 0, 28) then
    EXORA.Start(L, {
        id = "boomhood", pages = PAGES, simple = SIMPLE, defaults = DEFAULTS, deps = deps, features = features,
        -- the rows the library's player-status registry reads (Home > Targeting > Players)
        status = { saved = "Targeting/Players/Saved Statuses", friends = "Targeting/Players/Friends Are Friendly", teams = "Targeting/Players/Teams Set Status" },
    })
end
