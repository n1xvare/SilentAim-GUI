--==============================================================================
-- EXORA game script: PlaceId 189707 / GameId 65241 (whitelisted in loader.lua)
--   Minimal: loads the UI library, shows the loader window and the menu (with the built-in Settings page). Game features go into
--   `features(ctx)` later.
--==============================================================================
local ENV = (getgenv and getgenv()) or _G
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"

local EXORA = loadstring(game:HttpGet(BASE .. "main.lua?t=" .. os.time()))()   -- ?t= skips the CDN cache
local T, S, D = EXORA.T, EXORA.S, EXORA.D

local PAGES = {
    { name = "Main", id = "Main", icon = "gamepad", tabs = {
        { name = "General", left = {
            T("Example Toggle", false),
            S("Example Slider", 50, 0, 100),
            D("Example Dropdown", "One", { "One", "Two", "Three" }),
        } },
    } },
}

local L = EXORA.Loader.new({ title = "exora", minTime = 2 })
local steps = {
    { "Checking executor", function()
        return "Executor: " .. (identifyexecutor and identifyexecutor() or "unknown")
    end, 0.4 },
    { "Preparing interface...", nil, 0.4 },
}

if L:Run(steps, 0, 28) then
    EXORA.Start(L, { id = "ugc189707", pages = PAGES, simple = {}, defaults = {} })
end
