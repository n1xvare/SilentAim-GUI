--==============================================================================
-- EXORA standalone loading-screen GUI - ready-to-run example with detailed log lines.
-- Uses loader_gui.lua only (window + progress bar + log). No bypass, no menu, no game logic:
-- the steps below are generic diagnostics (executor, functions, services, player) so you can see
-- what a "more detailed log" loader looks like and wire your own steps the same way.
--
--   loadstring(game:HttpGet(BASE .. "loader_gui_example.lua?t=" .. os.time()))()
--   (getgenv().EXORA_BASE first if testing locally)
--==============================================================================
local ENV = (getgenv and getgenv()) or _G
-- public dist (obfuscated copies of this file, loader_gui.lua and bypass/custom.lua) at n1xvare/ExoraLoader;
-- the private source of truth stays in n1xvare/nova-assets (set EXORA_BASE to that, or a local server, to run from source)
local BASE = ENV.EXORA_BASE or "https://raw.githubusercontent.com/n1xvare/ExoraLoader/main/"

local Loader = loadstring(game:HttpGet(BASE .. "loader_gui.lua?t=" .. os.time()))()
local L = Loader.new({ title = "exora", minTime = 4.4, hold = 0.35 })

local steps = {
    { "Checking executor...", function()
        local name = (identifyexecutor and identifyexecutor()) or "unknown"
        return "Executor: " .. tostring(name)
    end, 0.4 },

    { "Checking environment functions...", function(self)
        local need = { "writefile", "readfile", "isfile", "getcustomasset", "hookmetamethod", "getnamecallmethod" }
        local missing = {}
        for _, fn in ipairs(need) do
            if not ENV[fn] then missing[#missing + 1] = fn end
        end
        if #missing > 0 then
            self:Log("Missing: " .. table.concat(missing, ", "), "warn", nil, 0.25)
        end
        return #missing == 0 and "All required functions present" or (#missing .. " function(s) missing")
    end, 0.4 },

    { "Waiting for the game to load...", function()
        if not game:IsLoaded() then game.Loaded:Wait() end
        return "Game loaded"
    end, 0.3 },

    { "Reading place/server info...", function()
        return ("PlaceId %d, JobId %s"):format(game.PlaceId, game.JobId ~= "" and game.JobId or "(studio)")
    end, 0.3 },

    { "Checking LocalPlayer...", function()
        local lp = game:GetService("Players").LocalPlayer
        if not lp then return "LocalPlayer not ready yet" end
        return "Player: " .. lp.Name .. " (UserId " .. lp.UserId .. ")"
    end, 0.3 },

    { "Counting client scripts...", function()
        local lp = game:GetService("Players").LocalPlayer
        local n = 0
        for _, c in ipairs({ lp:FindFirstChild("PlayerScripts"), lp:FindFirstChild("PlayerGui") }) do
            if c then
                for _, d in ipairs(c:GetDescendants()) do
                    if d:IsA("LocalScript") or d:IsA("ModuleScript") then n += 1 end
                end
            end
        end
        return n .. " script(s) found in PlayerScripts/PlayerGui"
    end, 0.3 },

    { "Downloading custom.lua...", function()
        local src = game:HttpGet(BASE .. "bypass/custom.lua?t=" .. os.time())   -- ?t= skips the CDN cache
        if type(src) ~= "string" or #src < 1 then error("custom.lua is empty or failed to download") end
        return ("%d bytes downloaded"):format(#src)
    end, 0.3 },

    { "Running custom.lua...", function()
        local src = game:HttpGet(BASE .. "bypass/custom.lua?t=" .. os.time())
        local fn, err = loadstring(src, "=bypass/custom.lua")
        if not fn then error("compile error: " .. tostring(err)) end
        local ran, runErr = pcall(fn)
        if not ran then error("runtime error: " .. tostring(runErr)) end
        return "custom.lua executed"
    end, 0.3 },

    { "Ready.", nil, 0.3 },
}

if L:Run(steps, 0, 95) then
    L:Finish()
else
    -- a step errored: L:Fail(...) was already called inside Run, window stays red for a few seconds
end
