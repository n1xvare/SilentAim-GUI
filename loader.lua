--==============================================================================
-- EXORA loader. Run:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/loader.lua"))()
--
-- It only works out WHICH GAME it is in and starts that game's script (games/<name>.lua). The game script pulls the UI library
-- (main.lua) itself, describes the menu and brings the game logic.
--
--   main.lua          UI library (loader window, menu, theme, config) - knows nothing about any game
--   loader.lua        this file: game detection -> game script
--   games/<name>.lua  one per game: loadstring(main.lua) + that game's menu pages and features
--
-- A game is recognised by its PlaceId / GameId, or by a characteristic instance (a part / folder that only that game has), which
-- also catches copies, private places and reserved servers whose ids differ. To add a game: write games/<name>.lua and add a row to GAMES.
--
-- After a teleport (server hop, rejoin) the loader is queued to run again in the new server (queue_on_teleport);
-- getgenv().EXORA_NO_QUEUE = true switches that off.
--
-- Testing: set getgenv().EXORA_BASE = "http://127.0.0.1:8766/" first to load everything from a local server;
-- getgenv().EXORA_GAME = "boomhood" forces a game script whatever the place is.
--==============================================================================
local ENV = (getgenv and getgenv()) or _G
local RAW = "https://raw.githubusercontent.com/n1xvare/SilentAim-GUI/main/"
ENV.EXORA_BASE = ENV.EXORA_BASE or RAW                    -- where main.lua, games/ and assets/ are fetched from
local BASE = ENV.EXORA_BASE

-- path = { "Workspace", "Ignored", "Drop" }: every name must exist one below the other (service first)
local function has(path)
    local cur = game
    for _, name in ipairs(path) do
        cur = cur and cur:FindFirstChild(name)
        if not cur then return false end
    end
    return true
end
local function all(...)
    local paths = { ... }
    return function() for _, p in ipairs(paths) do if not has(p) then return false end end return true end
end

-- Prefer distinct weapon protocols over generic Hood map folders. Several Des
-- clones also contain Ignored/Drop and MainEvent, which used to match Boom Hood.
local function classAt(path, class)
    local current = game
    for _, name in ipairs(path) do
        current = current and current:FindFirstChild(name)
        if not current then return false end
    end
    return current:IsA(class)
end

local function detectBoom()
    return not classAt({"ReplicatedStorage", "ZHDModWarn"}, "RemoteEvent")
        and classAt({"ReplicatedStorage", "Modules", "GunModule"}, "ModuleScript")
        and classAt({"ReplicatedStorage", "MainEvent"}, "RemoteEvent")
        and has({"Workspace", "Ignored", "Drop"})
end

local function detectDes()
    return classAt({"ReplicatedStorage", "Stands"}, "Folder")
        and classAt({"ReplicatedStorage", "MainEvent"}, "RemoteEvent")
        and classAt({"ReplicatedStorage", "MainModule"}, "ModuleScript")
end

local function detectZHD()
    return classAt({"ReplicatedStorage", "ZHDModWarn"}, "RemoteEvent")
end

local GAMES = {
    {
        id = "boomhood", name = "Boom Hood", script = "games/boomhood.lua",
        placeIds = { 113415569818535 },
        gameIds = { 10749136746 },
        -- characteristic parts of this game (Da Hood-like): the Ignored/Drop folder and the MainEvent remote
        detect = detectBoom,
    },
    {
        id = "ugc189707", name = "Game 189707", script = "games/ugc189707.lua",
        placeIds = { 189707 },
        gameIds = { 65241 },
    },
    {
        id = "silentaim", name = "Silent Aim", script = "games/silentaim_v2.lua",
        placeIds = { 72718817924627, 113928134622362 },
        gameIds  = { 10782067618 },
    },
    {
        id = "deshood", name = "Des Hood", script = "games/deshood.lua",
        placeIds = { 128225198869243, 70664629667557, 106336635595718, 140035373308930 },
        gameIds  = { 10781174241, 10781473376, 10779855347, 10787537586 },
        -- Des Hood has Stands folder in RS (distinguishes it from boomhood)
        detect   = detectDes,
    },
    {
        id = "zhd", name = "ZHD", script = "games/zhd.lua",
        placeIds = { 138014591158268 },
        gameIds  = { 10750223358 },
        -- ZHD-specific remote used as a fingerprint (not present in Boom Hood or other Da Hood clones)
        detect   = detectZHD,
    },
}

local function find()
    if ENV.EXORA_GAME then
        for _, g in ipairs(GAMES) do if g.id == ENV.EXORA_GAME then return g, "forced" end end
    end
    for _, g in ipairs(GAMES) do
        for _, id in ipairs(g.placeIds or {}) do if game.PlaceId == id then return g, "PlaceId" end end
        for _, id in ipairs(g.gameIds or {}) do if game.GameId == id then return g, "GameId" end end
    end
    for _, g in ipairs(GAMES) do
        if g.detect then
            local ok, hit = pcall(g.detect)
            if ok and hit then return g, "part" end
        end
    end
end

local function notify(text)
    warn("EXORA: " .. text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", { Title = "EXORA", Text = text, Duration = 6 })
    end)
end

if not game:IsLoaded() then game.Loaded:Wait() end

local game_, how = find()
if not game_ then
    -- the characteristic parts may still be streaming in: look once more after a moment
    task.wait(3)
    game_, how = find()
end
if not game_ then
    return notify("this game is not supported (PlaceId " .. game.PlaceId .. ")")
end

-- Respect the auto-rejoin toggle the user may have set from the GUI last session.
if isfile and isfile("EXORA/auto_rejoin_off") then ENV.EXORA_NO_QUEUE = true end

-- A server hop, a rejoin or any other teleport starts a new session: the menu would be gone. So the executor is asked to run this
-- loader again as soon as the next place has loaded (once per server: the job id tells servers apart).
do
    local queue = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if queue and not ENV.EXORA_NO_QUEUE and ENV.EXORA_QUEUED_JOB ~= game.JobId then
        ENV.EXORA_QUEUED_JOB = game.JobId
        local again = ("getgenv().EXORA_BASE = %q\nloadstring(game:HttpGet(%q .. \"loader.lua?t=\" .. os.time()))()"):format(BASE, BASE)
        pcall(queue, again)
    end
end

local ok, src = pcall(function() return game:HttpGet(BASE .. game_.script .. "?t=" .. os.time() .. "&r=" .. math.random(1, 2147483647)) end)   -- ?t=+rand busts both CDN and executor-level cache
if not ok or type(src) ~= "string" or #src < 50 then
    return notify("could not download " .. game_.script .. ": " .. tostring(src))
end
local fn, err = loadstring(src, "=" .. game_.script)
if not fn then return notify(game_.script .. ": " .. tostring(err)) end
local ran, runErr = pcall(fn)
if not ran then notify(game_.name .. " failed to start: " .. tostring(runErr)) end
